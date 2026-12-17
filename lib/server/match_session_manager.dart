// Nearby のホスト端末で、両クライアントの要求を受け付け、待機列・対戦セッション・席へ振り分けます。


import 'dart:convert';
import 'dart:math';

import 'transport/transport_endpoint.dart';

import 'engine/engine.dart';
import 'models/card_data.dart';
import 'models/move.dart';
import 'match_session/player_conn.dart';
import 'match_session/room.dart';
import 'match_session/room_broadcaster.dart';
import 'match_session/room_lifecycle.dart';
import 'match_session/room_match_service.dart';
import 'match_session/room_outcome.dart';
import 'match_session/room_timers.dart';
import 'match_session/seat.dart';
import 'match_session/room_events.dart';
import 'match_session/room_reason_ja.dart';
import 'match_session/room_config.dart';
import 'codec/message_codec.dart';
import '../protocol/protocol_types.dart';
import '../app_config.dart';



/// 端点から部屋と参加者を引くためのセッション ID と席の組です。
typedef _ConnRef = ({String sessionId, Seat seat});


/// マッチングの待機項目です。
///
/// 端点と要求条件、表示名、待機を開始したエポックミリ秒を保持します。
typedef _WaitingEntry = ({
  TransportEndpoint ws,
  String passphrase,
  String version,
  String name,
  int enqueuedAtMs,
});


/// ホスト端末内で待機者を組み合わせ、通信端点と対戦セッションの対応を管理する窓口です。
///
/// カード定義の読み込み後にマッチングを受理します。試合の進行は [RoomMatchService]、
/// 切断・期限の処理は [RoomLifecycle]、席別の通知は [RoomBroadcaster] に委ねます。
class MatchSessionManager {

  
  /// プロトコル版と合言葉の組から、待機者を到着順に引く待機列です。
  final Map<String, List<_WaitingEntry>> _waitingQueuesByKey = {};

  
  /// 待機中の端点から現在の待機列を逆引きする表です。
  ///
  /// 再要求・離脱・期限切れで更新します。
  final Map<TransportEndpoint, String> _waitingKeyByWs = {};

  
  /// 作成した各部屋のエンジンがシャッフルと自動選択に使う乱数源です。
  final Random _rng = Random();

  

  
  /// セッション ID から部屋を引く登録表です。
  ///
  /// 期限処理側にも同じマップを渡します。
  final Map<String, MatchSession> _sessionsById = {};

  
  /// マッチングが成立した端点から、そのセッション ID と席を引く索引です。
  final Map<TransportEndpoint, _ConnRef> _connIndex = {};

  
  /// 受信テキストを種別とトップレベルの引数に分解するデコーダーです。
  final MessageCodec _codec = MessageCodec();

  
  /// 各部屋に保持したタイマーを操作する、進行・裁定・期限処理共通の管理役です。
  final RoomTimers _timers = RoomTimers();

  
  /// 部屋の状態・裁定を席ごとの端点へ配信する処理です。
  final RoomBroadcaster _broadcaster = RoomBroadcaster();

  
  /// 通常のターン解決を経ずに勝敗または無効試合を通知する処理です。
  late final RoomOutcome _outcome =
      RoomOutcome(timers: _timers, broadcaster: _broadcaster);

  
  /// 部屋登録と端点の索引を連動させて、切断・期限到達を処理する管理役です。
  late final RoomLifecycle _lifecycle = RoomLifecycle(
    roomsByCode: _sessionsById,
    timers: _timers,
    broadcaster: _broadcaster,
    outcome: _outcome,
    removeConnIndex: (ws) {
      _connIndex.remove(ws);
    },
  );

  
  /// 現在のカード定義を使用して試合を進行するサービスです。
  ///
  /// [loadCards] が差し替えます。
  late RoomMatchService _matchService;

  
  /// ホストの山札生成に使うカード定義です。
  ///
  /// 配信用の元 JSON とは別に保持します。
  List<CardData> _allCards = const [];

  
  /// [loadCards] によるカード定義の変換が完了したかどうか。
  ///
  /// カードの件数は表しません。
  bool _loaded = false;

  
  /// カタログ照会にそのまま返す JSON の一覧です。
  ///
  /// 空ならカード一覧ではなくエラーを返します。
  List<dynamic> _cardCatalogJson = const [];

  
  /// 配信用カタログの版です。
  ///
  /// `null` は未登録を表し、マッチングのプロトコル版とは別の値です。
  String? _cardCatalogVersion;

  
  /// セッション ID で登録中の部屋を参照するビューです。
  ///
  /// スナップショットではありません。
  Iterable<MatchSession> get rooms => _sessionsById.values;

  
  /// [jsonStr] の配列を対戦用の [CardData] に変換し、試合開始に使うサービスを更新します。
  ///
  /// 全要素の変換後にマッチングを受理します。JSON が不正または配列でなければ
  /// [FormatException]、要素やフィールドの型が合わなければ [TypeError] で [Future] が完了します。
  /// 配信する元の JSON とその版は [setCardCatalog] で別に登録します。
  Future<void> loadCards(String jsonStr) async {

    
    final raw = jsonDecode(jsonStr);

    
    if (raw is! List) {
      throw FormatException('Expected JSON list for cards');
    }

    
    _allCards = raw
        .map((e) => CardData.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    _loaded = true;

    
    _matchService = RoomMatchService(
      allCards: _allCards,
      timers: _timers,
      broadcaster: _broadcaster,
      outcome: _outcome,
      touch: _lifecycle.touch,
    );
  }

  
  /// 配信用の [catalog] と [version] を関連付けます。
  ///
  /// ホスト初期化時には、対戦用に読み込んだアセットの JSON 配列とそのテキストのハッシュを受け取ります。
  void setCardCatalog(
      {required List<dynamic> catalog, required String version}) {
    _cardCatalogJson = catalog;
    _cardCatalogVersion = version;
  }

  
  
  
  /// [ws] に配信用カタログを返し、[knownVersion] と版が同じなら変更なしの通知だけを返します。
  ///
  /// 版が未登録または一覧が空ならエラーを送ります。Nearby クライアント自身のカタログ要求は
  /// 通常この経路を通らず、各端末の同梱アセットから応答されます。
  void sendCardCatalog(TransportEndpoint ws, {String? knownVersion}) {
    final v = _cardCatalogVersion;
    if (v == null || _cardCatalogJson.isEmpty) {
      ws.sink
          .add(jsonEncode(SessionEvents.error('card_catalog is not available')));
      return;
    }

    if (knownVersion != null && knownVersion == v) {
      ws.sink.add(
        jsonEncode({
          'type': OutgoingTypes.cardCatalog,
          'payload': {
            'version': v,
            'notModified': true,
          },
        }),
      );
      return;
    }

    ws.sink.add(
      jsonEncode({
        'type': OutgoingTypes.cardCatalog,
        'payload': {
          'version': v,
          'cards': _cardCatalogJson,
        },
      }),
    );
  }

  
  /// カード未読み込みの管理状態を作り、同じ部屋を扱う進行・期限・裁定・配信処理を接続します。
  MatchSessionManager() {
    _matchService = RoomMatchService(
      allCards: _allCards,
      timers: _timers,
      broadcaster: _broadcaster,
      outcome: _outcome,
      touch: _lifecycle.touch,
    );
  }

  
  
  
  
  /// 登録中の部屋と衝突しない ID を返します。
  ///
  /// 10 回とも既存の ID に一致した場合は [StateError] を送出します。
  String _newSessionId() {
    for (int i = 0; i < 10; i++) {
      final sessionId = _newId();
      if (!_sessionsById.containsKey(sessionId)) return sessionId;
    }
    throw StateError('failed to generate unique sessionId');
  }

  /// セッション ID の候補として 16 バイトの乱数を小文字の 16 進表記にします。
  String _newId() {
    final r = Random.secure();
    const hex = '0123456789abcdef';
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    return b.map((v) => hex[(v >> 4) & 0xF] + hex[v & 0xF]).join();
  }

  
  /// 呼び出し時点で期限切れの待機者を取り除き、続いて登録中の部屋の期限を判定します。
  ///
  /// このメソッド自身は定期実行を開始せず、Nearby のホスト初期化処理からも定期登録されません。
  void sweepExpiredRooms() {
    _sweepMatchWaiting();
    _lifecycle.sweepExpiredRooms();
  }

  
  
  
  
  
  /// 現在も同じ列にいる待機者の経過時間を調べ、期限切れの登録を外してその端点に知らせます。
  ///
  /// 期限の通知に失敗しても待機者は戻さず、ほかの待機者の確認を続けます。
  void _sweepMatchWaiting() {
    if (_waitingQueuesByKey.isEmpty) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final timeoutMs = RoomConfig.matchmakingWaitTimeout.inMilliseconds;

    final keys = _waitingQueuesByKey.keys.toList(growable: false);
    for (final key in keys) {
      final q = _waitingQueuesByKey[key];
      if (q == null || q.isEmpty) {
        _waitingQueuesByKey.remove(key);
        continue;
      }

      
      final kept = <_WaitingEntry>[];
      for (final e in q) {
        final stillInSameQueue = _waitingKeyByWs[e.ws] == key;
        if (!stillInSameQueue) {
          continue;
        }
        final ageMs = nowMs - e.enqueuedAtMs;
        if (ageMs >= timeoutMs) {
          
          _waitingKeyByWs.remove(e.ws);
          try {
            e.ws.sink.add(jsonEncode(SessionEvents.error(matchmakingWaitTimeout)));
          } catch (_) {
            
          }
          continue;
        }
        kept.add(e);
      }

      if (kept.isEmpty) {
        _waitingQueuesByKey.remove(key);
      } else {
        _waitingQueuesByKey[key] = kept;
      }
    }
  }

  
  /// [ws] からの [raw] をデコードし、要求の種別に対応した処理へ渡します。
  ///
  /// 要求の外形が不正ならエラーを返し、振り分け中の例外も送信元へ通知します。
  /// JSON 構文エラーは振り分け前に発生するため、この例外処理の対象外です。
  void handleMessage(TransportEndpoint ws, Object? raw) {

    
    final decoded = _codec.decode(raw);

    
    if (decoded == null) {
      ws.sink.add(jsonEncode(SessionEvents.error('invalid message')));
      return;
    }

    try {
      _dispatch(ws, decoded);
    } catch (e) {
      
      ws.sink.add(jsonEncode(SessionEvents.error(e.toString())));
    }
  }

  
  /// [ws] の待機登録を外すか、所属する部屋の切断処理を呼びます。
  ///
  /// どちらにも登録されていなければ何もしません。端点の物理的な切断を監視する処理ではありません。
  void onSocketClosed(TransportEndpoint ws) {

    
    
    if (_removeFromWaiting(ws)) {
      return;
    }

    
    final ref = _connIndex.remove(ws);

    
    if (ref == null) {
      final found = _findRoomAndPlayerBySocketFallback(ws);
      if (found == null) return;
      final (room, player) = found;

      _lifecycle.onSocketClosed(room, player);
      return;
    }

    
    final room = _sessionsById[ref.sessionId];
    if (room == null) return;

    final player = ref.seat == Seat.a ? room.a : room.b;
    if (player == null) return;

    _lifecycle.onSocketClosed(room, player);
  }

  
  /// [msg] の種別に従ってカタログ、待機列、または参加中の部屋へ振り分け、未知の種別にはエラーを返します。
  void _dispatch(TransportEndpoint ws, IncomingMessage msg) {

    switch (msg.type) {

      case IncomingTypes.requestCardCatalog:
        
        sendCardCatalog(ws, knownVersion: msg.read<String>('knownVersion'));
        return;

      case IncomingTypes.match:
        _handleMatch(ws, msg);
        return;

      case IncomingTypes.ready:
        
        _handleReady(ws);
        return;

      case IncomingTypes.draftMove:
        
        _handleDraftMove(ws, msg);
        return;

      case IncomingTypes.submitMove:
        
        _handleSubmitMove(ws, msg);
        return;

      case IncomingTypes.leave:
        
        _handleLeave(ws);
        return;

      case IncomingTypes.revealDone:
        _handleRevealDone(ws, msg);
        return;

      case IncomingTypes.forfeit:
        
        _handleForfeit(ws);
        return;

      default:
        ws.sink.add(jsonEncode(SessionEvents.error('unknown type: ${msg.type}')));
        return;
    }
  }

  /// 演出完了通知を所属席と次ターン番号に結び付けます。
  ///
  /// 席が見つからない場合やターンが数値でない場合は通知を無視します。
  void _handleRevealDone(TransportEndpoint ws, IncomingMessage msg) {
    final found = _findBySocket(ws);
    if (found == null) {
      return;
    }

    final (room, player) = found;

    final turn = _readInt(msg.data['turn']);
    if (turn == null) {
      return;
    }

    _matchService.revealDone(room, player, turn: turn);
  }

  
  /// [ws] の所属席を準備完了として進行処理に渡し、未入室ならエラーを返します。
  void _handleReady(TransportEndpoint ws) {
    
    final found = _findBySocket(ws);
    if (found == null) {
      ws.sink.add(jsonEncode(SessionEvents.error('not in a room')));
      return;
    }

    final (room, player) = found;
    _matchService.setReady(room, player);
  }

  
  
  /// [ws] の席とターンを確認し、3 枠の選択途中の ID を進行処理に渡します。
  ///
  /// フィールドの省略や `null` は空き枠とし、それ以外の値は文字列であることを要求します。
  void _handleDraftMove(TransportEndpoint ws, IncomingMessage msg) {
    
    final found = _findBySocket(ws);
    if (found == null) {
      ws.sink.add(jsonEncode(SessionEvents.error('not in a room')));
      return;
    }

    final (room, player) = found;

    final turn = _readInt(msg.data['turn']);
    if (turn == null) {
      ws.sink.add(jsonEncode(SessionEvents.error('turn is required')));
      return;
    }

    
    final left = msg.containsKey('left') ? msg.data['left'] as String? : null;

    
    final mid = msg.containsKey('mid') ? msg.data['mid'] as String? : null;

    
    final right =
        msg.containsKey('right') ? msg.data['right'] as String? : null;

    _matchService.updateDraftMove(room, player,
        turn: turn, left: left, mid: mid, right: right);
  }

  
  /// [ws] の所属席・数値のターン・文字列の 3 枠が揃った要求から確定配置を作ります。
  ///
  /// 手札への所属と重複の確認は、両者の配置が揃った後にエンジンが行います。
  void _handleSubmitMove(TransportEndpoint ws, IncomingMessage msg) {
    
    final found = _findBySocket(ws);
    if (found == null) {
      ws.sink.add(jsonEncode(SessionEvents.error('not in a room')));
      return;
    }

    final (room, player) = found;

    final turn = _readInt(msg.data['turn']);

    
    final left = msg.read<String>('left');

    
    final mid = msg.read<String>('mid');

    
    final right = msg.read<String>('right');

    if (turn == null || left == null || mid == null || right == null) {
      ws.sink.add(
          jsonEncode(SessionEvents.error('turn/left/mid/right are required')));
      return;
    }

    final move = Move(left: left, mid: mid, right: right);
    _matchService.submitMove(room, player, turn: turn, move: move);
  }



  
  /// 離脱要求を切断として処理した後、送信元の端点に対して終了を要求します。
  void _handleLeave(TransportEndpoint ws) {
    onSocketClosed(ws);
    ws.sink.close();
  }

  

  
  
  
  
  /// [ws] の待機登録を解除し、逆引き登録が存在していたかどうかを返します。
  ///
  /// 解除の結果待機者がいなくなった列も削除します。
  bool _removeFromWaiting(TransportEndpoint ws) {
    final key = _waitingKeyByWs.remove(ws);
    if (key == null) return false;

    final q = _waitingQueuesByKey[key];
    if (q == null) return true;

    q.removeWhere((e) => identical(e.ws, ws));
    if (q.isEmpty) {
      _waitingQueuesByKey.remove(key);
    }
    return true;
  }

  /// [version] と [passphrase] を用いて、同じ条件の待機者が入る列のキーを作ります。
  String _matchKey({required String passphrase, required String version}) {
    return '$version::$passphrase';
  }

  /// 要求条件を検査し、同じ列に相手がいればセッションを作り、いなければ [ws] を待機させます。
  ///
  /// 名前・合言葉・プロトコル版は文字列として受け取り、前後の空白を除いてから検査します。合言葉は
  /// UTF-16 コード単位で 1〜10、版は [AppConfig.matchProtocolVersion] との完全一致が条件です。
  void _handleMatch(TransportEndpoint ws, IncomingMessage msg) {

    
    if (!_loaded) {
      ws.sink.add(jsonEncode(SessionEvents.error(cardsNotLoaded)));
      return;
    }

    final name = msg.read<String>('name')?.trim();
    if (name == null || name.isEmpty) {
      ws.sink.add(jsonEncode(SessionEvents.error(nameIsRequired)));
      return;
    }

    final passphrase = msg.read<String>('passphrase')?.trim();
    if (passphrase == null || passphrase.isEmpty) {
      ws.sink.add(jsonEncode(SessionEvents.error('passphrase is required')));
      return;
    }
    if (passphrase.length > 10) {
      ws.sink.add(jsonEncode(SessionEvents.error('passphrase must be <= 10 chars')));
      return;
    }

    final version = msg.read<String>('clientVersion')?.trim();
    if (version == null || version.isEmpty) {
      ws.sink.add(jsonEncode(SessionEvents.error('clientVersion is required')));
      return;
    }

    
    if (version != AppConfig.matchProtocolVersion) {
      ws.sink.add(
        jsonEncode(
          SessionEvents.error(
            'version mismatch: server=${AppConfig.matchProtocolVersion} client=$version',
          ),
        ),
      );
      return;
    }

    
    _removeFromWaiting(ws);

    final key = _matchKey(passphrase: passphrase, version: version);
    final q = _waitingQueuesByKey.putIfAbsent(key, () => <_WaitingEntry>[]);

    
    // 再要求などで現在の登録先と一致しない先頭項目を飛ばし、最初の有効な待機者を A 席にします。
    while (q.isNotEmpty && _waitingKeyByWs[q.first.ws] != key) {
      q.removeAt(0);
    }

    if (q.isNotEmpty) {
      
      final other = q.removeAt(0);
      _waitingKeyByWs.remove(other.ws);
      if (q.isEmpty) {
        _waitingQueuesByKey.remove(key);
      }

      
      final room = _createSession(other.ws, name: other.name);

      
      room.b = PlayerConn(ws: ws, name: name, seat: Seat.b);
      _lifecycle.touch(room);
      _connIndex[ws] = (sessionId: room.sessionId, seat: Seat.b);

      
      // 各席へ所属と席を知らせてから、同じ部屋について席別の初期状態を配信します。
      _broadcaster.sendSessionJoined(room, Seat.a);
      _broadcaster.sendSessionJoined(room, Seat.b);
      _broadcaster.broadcastState(room);
      return;
    }

    
    q.add((
      ws: ws,
      passphrase: passphrase,
      version: version,
      name: name,
      enqueuedAtMs: DateTime.now().millisecondsSinceEpoch,
    ));
    _waitingKeyByWs[ws] = key;

    ws.sink.add(
      jsonEncode({
        'type': OutgoingTypes.matchWaiting,
        'payload': {
          'passphrase': passphrase,
          'clientVersion': version,
        },
      }),
    );
  }

  
  
  
  
  
  
  
  /// [ws] の席が進行中の試合で降参した場合だけ、相手の勝利を理由付きで通知します。
  void _handleForfeit(TransportEndpoint ws) {

    
    final ref = _connIndex[ws];

    
    final found = ref == null ? _findRoomAndPlayerBySocketFallback(ws) : null;
    final room = ref != null ? _sessionsById[ref.sessionId] : found?.$1;
    final player = ref != null
        ? ((ref.seat == Seat.a) ? room?.a : room?.b)
        : found?.$2;

    if (room == null || player == null) {
      return;
    }

    
    final state = room.state;
    if (state == null || state.finished == true) {
      return;
    }

    
    _outcome.forceWin(room, winner: player.seat.opponent, reason: 'manual_forfeit');
  }

  
  /// 先に待機していた [ws] と [name] を A 席に登録し、部屋と逆引き索引を作ります。
  MatchSession _createSession(TransportEndpoint ws, {required String name}) {
    
    final sessionId = _newSessionId();

    final room = MatchSession(
      sessionId: sessionId,
      engine: ShusouseiEngine(rng: _rng),
    );

    
    room.a = PlayerConn(ws: ws, name: name, seat: Seat.a);

    _sessionsById[sessionId] = room;
    _lifecycle.touch(room);
    _connIndex[ws] = (sessionId: sessionId, seat: Seat.a);
    return room;
  }

  
  /// [ws] の部屋と参加者を返し、逆引き索引がない場合だけ全室から検索します。
  ///
  /// 対応する部屋または席がなければ `null` を返します。
  (MatchSession, PlayerConn)? _findBySocket(TransportEndpoint ws) {

    
    final ref = _connIndex[ws];

    
    if (ref != null) {

      
      final room = _sessionsById[ref.sessionId];
      if (room == null) return null;

      
      final player = ref.seat == Seat.a ? room.a : room.b;
      if (player == null) return null;

      return (room, player);
    }

    
    return _findRoomAndPlayerBySocketFallback(ws);
  }

  
  
  /// 登録中の各部屋で [ws] に対応する席を探し、見つかったときは逆引き索引も復元します。
  (MatchSession, PlayerConn)? _findRoomAndPlayerBySocketFallback(TransportEndpoint ws) {

    
    
    for (final room in _sessionsById.values) {

      
      if (room.a?.ws == ws) {
        _connIndex[ws] = (sessionId: room.sessionId, seat: Seat.a);
        return (room, room.a!);
      }

      
      if (room.b?.ws == ws) {
        _connIndex[ws] = (sessionId: room.sessionId, seat: Seat.b);
        return (room, room.b!);
      }
    }

    
    return null;
  }

  
  /// ターン番号用に数値 [v] を整数へ変換します。
  ///
  /// 数値以外は `null` です。整数でない数値は小数部分を切り捨て、文字列の数値は解釈しません。
  static int? _readInt(dynamic v) {
    
    if (v is int) return v;
    
    if (v is num) return v.toInt();
    return null;
  }
}
