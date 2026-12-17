// 端末間の Nearby ペイロードと対戦メッセージの境界です。ホストでは同じ端末内のセッション管理に要求を渡します。

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:nearby_connections/nearby_connections.dart';

import '../../protocol/protocol_types.dart';
import 'package:shusousei/server/match_session_manager.dart';
import 'package:shusousei/server/transport/transport_endpoint.dart';

/// 近距離接続一件の送受信を、ホストのセッション管理と各端末の受信ストリームに振り分けます。
///
/// 両端末ともカードカタログ要求には自端末のアセットで応答します。その他の対戦要求はホストで処理します。
class NearbyClient {
  /// 画面とカタログの購読者に同じ通知を配信するコントローラーです。
  final _inbound = StreamController<Map<String, dynamic>>.broadcast();
  /// 購読中に発生した対戦通知、カタログ応答、エラーを配信するストリームです。購読前の通知は再送しません。
  Stream<Map<String, dynamic>> get messages => _inbound.stream;

  /// 終了要求を受けて以後の送受信を取り込まない状態かどうかを示します。
  bool _closed = false;
  /// ホストと参加端末のどちらの経路を使うか設定済みかどうかを示します。
  bool _roleDecided = false;
  /// この端末がセッション管理とゲーム判定を担当するホストかどうかを示します。
  bool _isHost = false;

  /// Nearby から渡された相手端末の ID です。役割の設定前は `null` です。
  String? _remoteEndpointId;
  /// 生成時に設定する送信許可フラグです。物理接続を問い合わせた結果ではありません。
  bool _remoteConnected = false;

  /// カードの初期化後に設定するホストのセッション管理です。参加側は保有しません。
  MatchSessionManager? _server;
  /// ホスト自身の要求と応答を、相手端末からの要求と区別する接続です。
  late final _LocalEndpoint _localEndpoint;
  /// 相手端末を送信元として識別し、その端末に応答を返すための接続です。
  _RemoteEndpoint? _remoteEndpoint;
  /// ホストがカードの初期化を終え、蓄えた要求を処理できる状態かどうかを示します。
  bool _serverReady = false;

  /// ホスト初期化中に自端末から届いた未処理の要求マップを保持します。
  final List<Map<String, dynamic>> _pendingLocal = [];
  /// ホスト初期化中に相手端末から届いた未処理の JSON 文字列を保持します。
  final List<String> _pendingRemoteRaw = [];

  /// ホストへの応答を自端末の受信ストリームに渡す接続を用意します。
  NearbyClient._() {
    _localEndpoint = _LocalEndpoint(onSend: _deliverToLocal);
  }

  /// [endpointId] を相手に、ホストまたは参加端末の通信経路を用意します。
  ///
  /// [isHost] ならセッション管理の初期化を開始しますが、その完了も Nearby の接続結果も待たずに返します。
  factory NearbyClient.nearby({
    required String endpointId,
    required bool isHost,
  }) {
    final c = NearbyClient._();
    c._roleDecided = true;
    c._isHost = isHost;
    c._remoteEndpointId = endpointId;
    c._remoteConnected = true;
    c._remoteEndpoint = _RemoteEndpoint(
      endpointId: endpointId,
      onSendToRemote: c._sendToRemote,
    );

    if (isHost) {
      unawaited(c._initHostServer());
    }

    return c;
  }

  /// 接続要求を承認し、バイト列ペイロードの受信処理を登録します。
  ///
  /// ID がない場合は [StateError] を送出します。この呼び出しの完了と接続結果の通知は別です。
  Future<void> acceptNearbyConnection() async {
    final id = _remoteEndpointId;
    if (id == null) {
      throw StateError('remote endpoint is not set');
    }

    await Nearby().acceptConnection(
      id,
      onPayLoadRecieved: (endpointId, payload) {
        if (payload.type != PayloadType.BYTES) return;
        final bytes = payload.bytes;
        if (bytes == null) return;
        _onRemoteBytes(bytes);
      },
      onPayloadTransferUpdate: (_, _) {},
    );
  }

  /// [msg] を種別と役割によって自端末または相手端末に渡します。
  ///
  /// カタログは自端末で応答します。他の要求はホストなら初期化後に処理し、参加側なら JSON で送信します。終了後は何もしません。
  void send(Map<String, dynamic> msg) {
    if (_closed) return;

    final type = msg['type'];
    if (type == IncomingTypes.requestCardCatalog) {
      final knownVersion = msg['knownVersion'] as String?;
      unawaited(_handleRequestCardCatalog(knownVersion: knownVersion));
      return;
    }

    if (!_roleDecided) {
      _deliverToLocal(_errorEvent('Nearby接続が未確立です。オンライン入口でホスト/参加を選択してください。'));
      return;
    }

    if (_isHost) {
      if (!_serverReady) {
        _pendingLocal.add(msg);
        return;
      }
      _deliverToServer(_localEndpoint, jsonEncode(msg));
      return;
    }

    _sendToRemote(jsonEncode(msg));
  }

  /// 以後の送受信を無効にし、切断、全エンドポイントの停止、受信ストリームの終了を要求します。
  ///
  /// 再度の呼び出しは何もしません。プラットフォーム側の切断完了は待ちません。
  void close() {
    if (_closed) return;
    _closed = true;

    final id = _remoteEndpointId;
    if (id != null) {
      try {
        Nearby().disconnectFromEndpoint(id);
      } catch (_) {}
    }

    try {
      Nearby().stopAllEndpoints();
    } catch (_) {}

    unawaited(_inbound.close());
  }

  /// 同梱 JSON の UTF-8 表現から版を算出し、カタログまたは変更なしの応答を自端末に配信します。
  ///
  /// [knownVersion] が一致すればカード配列を省略します。読み込みやデコードの失敗はエラー通知に変換します。
  Future<void> _handleRequestCardCatalog({String? knownVersion}) async {
    try {
      final jsonStr = await rootBundle.loadString('assets/card_data.json');
      final version = sha256.convert(utf8.encode(jsonStr)).toString();

      if (knownVersion != null && knownVersion == version) {
        _deliverToLocal({
          'type': OutgoingTypes.cardCatalog,
          'payload': {'version': version, 'notModified': true},
        });
        return;
      }

      final cards = jsonDecode(jsonStr);
      _deliverToLocal({
        'type': OutgoingTypes.cardCatalog,
        'payload': {'version': version, 'cards': cards},
      });
    } catch (e) {
      _deliverToLocal(_errorEvent('card_catalog load failed: $e'));
    }
  }

  /// ホストのセッション管理にカード定義と配信用カタログを登録し、待機中の要求を処理します。
  Future<void> _initHostServer() async {
    try {
      final s = MatchSessionManager();

      final jsonStr = await rootBundle.loadString('assets/card_data.json');
      await s.loadCards(jsonStr);

      final version = sha256.convert(utf8.encode(jsonStr)).toString();
      final catalog = jsonDecode(jsonStr);
      if (catalog is List) {
        s.setCardCatalog(catalog: catalog, version: version);
      } else {
        s.setCardCatalog(catalog: const [], version: version);
      }

      _server = s;
      _serverReady = true;

      // キューをまたいだ到着順には並べ替えず、自端末の要求をすべて処理してから相手端末の要求を処理します。
      for (final m in _pendingLocal) {
        _deliverToServer(_localEndpoint, jsonEncode(m));
      }
      _pendingLocal.clear();

      for (final raw in _pendingRemoteRaw) {
        _deliverToServer(_remoteEndpoint!, raw);
      }
      _pendingRemoteRaw.clear();
    } catch (e) {
      _deliverToLocal(_errorEvent('server init failed: $e'));
    }
  }

  /// [bytes] を不正な UTF-8 の置換を許して読み取り、端末の役割で振り分けます。
  ///
  /// ホストは文字列をセッション管理に渡します。参加側は JSON オブジェクトを通知として配信し、それ以外をエラー通知にします。
  void _onRemoteBytes(Uint8List bytes) {
    if (_closed) return;

    final raw = utf8.decode(bytes, allowMalformed: true);

    if (!_roleDecided) {
      _deliverToLocal(_errorEvent('received before role decided'));
      return;
    }

    if (_isHost) {
      final ep = _remoteEndpoint;
      if (ep == null) return;

      if (!_serverReady) {
        _pendingRemoteRaw.add(raw);
        return;
      }

      _deliverToServer(ep, raw);
      return;
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        _deliverToLocal(decoded);
      } else if (decoded is Map) {
        _deliverToLocal(decoded.cast<String, dynamic>());
      } else {
        _deliverToLocal(_errorEvent('invalid server message'));
      }
    } catch (e) {
      _deliverToLocal(_errorEvent('invalid json from host: $e'));
    }
  }

  /// 送信元 [from] を添えてホストに [raw] を渡します。初期化前は自端末にエラーを通知します。
  void _deliverToServer(TransportEndpoint from, Object raw) {
    final s = _server;
    if (s == null) {
      _deliverToLocal(_errorEvent('server not ready'));
      return;
    }

    s.handleMessage(from, raw);
  }

  /// 終了していない受信ストリームへ [msg] を追加します。
  void _deliverToLocal(Map<String, dynamic> msg) {
    if (_closed) return;
    _inbound.add(msg);
  }

  /// JSON 文字列 [raw] を UTF-8 バイト列にして相手端末へ送信要求します。
  ///
  /// 接続情報の欠落と同期例外は自端末に通知します。送信 Future は待たず、配信の成否は確認しません。
  void _sendToRemote(String raw) {
    if (_closed) return;
    if (!_remoteConnected) {
      _deliverToLocal(_errorEvent('remote not connected'));
      return;
    }

    final id = _remoteEndpointId;
    if (id == null) {
      _deliverToLocal(_errorEvent('remote endpoint is null'));
      return;
    }

    try {
      Nearby().sendBytesPayload(id, Uint8List.fromList(utf8.encode(raw)));
    } catch (e) {
      _deliverToLocal(_errorEvent('send failed: $e'));
    }
  }

  /// [message] を通常の受信経路に載せる `error` 通知にします。
  static Map<String, dynamic> _errorEvent(String message) {
    return {
      'type': OutgoingTypes.error,
      'payload': {'message': message},
    };
  }
}

/// ホストのセッション管理から自端末への応答を受ける接続です。
class _LocalEndpoint implements TransportEndpoint {
  @override
  final TransportSink sink;

  _LocalEndpoint({required void Function(Map<String, dynamic>) onSend})
    : sink = _LocalSink(onSend: onSend);
}

/// ホストの応答を JSON から復号し、同じ端末の受信側に渡す送信口です。
class _LocalSink implements TransportSink {
  _LocalSink({required this.onSend});

  /// オブジェクトとして読めた応答と、変換に失敗したときのエラーの通知先です。
  final void Function(Map<String, dynamic>) onSend;

  /// [data] をオブジェクトにして [onSend] に渡し、不正な応答はエラー通知にします。
  @override
  void add(String data) {
    try {
      final decoded = jsonDecode(data);
      if (decoded is Map<String, dynamic>) {
        onSend(decoded);
        return;
      }
      if (decoded is Map) {
        onSend(decoded.cast<String, dynamic>());
        return;
      }
      onSend({
        'type': OutgoingTypes.error,
        'payload': {'message': 'invalid server message'},
      });
    } catch (e) {
      onSend({
        'type': OutgoingTypes.error,
        'payload': {'message': 'invalid json: $e'},
      });
    }
  }

  /// ローカル送信口の終了では Nearby の接続や受信ストリームを閉じません。
  @override
  void close([int? closeCode, String? closeReason]) {}
}

/// セッション管理から相手端末への応答を [TransportSink] に渡す接続です。
class _RemoteEndpoint implements TransportEndpoint {
  _RemoteEndpoint({required this.endpointId, required this.onSendToRemote})
    : sink = _RemoteSink(
        endpointId: endpointId,
        onSendToRemote: onSendToRemote,
      );

  /// 送信口を作るときに渡した相手端末の ID です。
  final String endpointId;
  /// 応答 JSON を相手へ転送するコールバックです。
  final void Function(String raw) onSendToRemote;

  @override
  final TransportSink sink;
}

/// サーバー応答を JSON のまま渡し、終了時は相手との切断を要求する送信口です。
class _RemoteSink implements TransportSink {
  _RemoteSink({required this.endpointId, required this.onSendToRemote});

  /// 切断要求の対象となる Nearby の ID です。
  final String endpointId;
  /// セッション管理が生成した応答 JSON の転送先です。
  final void Function(String raw) onSendToRemote;

  /// [data] を再エンコードせず [onSendToRemote] に引き渡します。
  @override
  void add(String data) {
    onSendToRemote(data);
  }

  /// 相手端末との切断を要求します。[closeCode] と [closeReason] は Nearby に渡しません。
  @override
  void close([int? closeCode, String? closeReason]) {
    try {
      Nearby().disconnectFromEndpoint(endpointId);
    } catch (_) {}
  }
}
