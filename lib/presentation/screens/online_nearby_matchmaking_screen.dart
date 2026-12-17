// Nearby Connections による広告・探索、相手の確認、接続済みポートのロビーへの受け渡しを扱います。
import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:nearby_connections/nearby_connections.dart';

import '../../infrastructure/nearby/game_server_transport.dart';
import '../../infrastructure/nearby/nearby_client.dart';
import '../../infrastructure/nearby/nearby_service_id.dart';
import '../widgets/glass_panel.dart';
import '../widgets/table_background.dart';
import 'online_matchmaking_lobby_screen.dart';

/// 近距離接続の役割です。
///
/// `host` は広告を出して端末内の対戦サーバーを担当し、`client` はホストを探索します。
enum OnlineNearbyRole { host, client }

/// 同じ合言葉に対応するサービスを広告または探索し、接続後に [OnlineMatchmakingLobbyScreen] を開く画面です。
class OnlineNearbyMatchmakingScreen extends StatefulWidget {
  /// 入力画面で選んだ [role]、[name]、[passphrase] で近距離接続を開始します。
  const OnlineNearbyMatchmakingScreen({
    super.key,
    required this.role,
    required this.name,
    required this.passphrase,
  });

  /// 広告して待つか、発見した端末に接続を要求するかの区別です。
  final OnlineNearbyRole role;
  /// 近距離通信で相手に通知し、ロビーの参加要求にも使う自分の表示名です。
  final String name;
  /// [nearbyServiceId] によるサービス識別子の生成と、ロビーでの組み合わせに使う入力値です。
  final String passphrase;

  @override
  State<OnlineNearbyMatchmakingScreen> createState() =>
      _OnlineNearbyMatchmakingScreenState();
}

/// 探索コールバックで受け取る接続候補です。
///
/// 端末の出入りは名前ではなく [id] で照合します。
class _DiscoveredEndpoint {
  _DiscoveredEndpoint({
    required this.id,
    required this.name,
    required this.serviceId,
  });

  /// 接続要求と候補の更新・削除に用いる Nearby のエンドポイント識別子です。
  final String id;
  /// 一覧に表示する相手の名前です。
  ///
  /// 空文字列なら画面上では `Unknown` を表示します。
  final String name;
  /// 探索コールバックが返したサービス識別子です。
  ///
  /// 接続要求の宛先には [id] を使います。
  final String serviceId;
}

/// 広告待ち、探索、接続要求、接続結果を表す表示状態です。
///
/// ロビー遷移には表示状態以外に承諾処理の完了も必要です。
enum _Phase { starting, waiting, discovering, connecting, connected, error }

/// 探索した端末と接続手続きの状態を保持し、成立した接続を一度だけロビーへ渡します。
class _OnlineNearbyMatchmakingScreenState
    extends State<OnlineNearbyMatchmakingScreen> {
  /// 現在発見されている候補です。
  ///
  /// 同じエンドポイント識別子を再発見したときは、その候補の行を置き換えます。
  final List<_DiscoveredEndpoint> _found = [];
  /// 接続開始通知に名前がない場合に使う、発見時のエンドポイント識別子と名前の対応です。
  final Map<String, String> _seenNames = {};

  _Phase _phase = _Phase.starting;
  String _status = '準備中...';

  /// 接続確認ダイアログをこの画面ですでに予約したかどうかを示します。
  bool _acceptDialogShown = false;
  /// この端末が相手を選び、ペイロード受信を登録する接続承諾呼び出しが完了したかどうかを示します。
  bool _accepted = false;
  /// Nearby が接続結果として `CONNECTED` を通知したかどうかを示します。
  bool _connected = false;
  /// ロビーへの遷移を開始して接続の後始末を引き渡したかどうかを示します。
  bool _navigated = false;

  /// 承諾時に生成し、ロビーへ渡すまでこの画面が保持する通信クライアントです。
  NearbyClient? _wsClient;

  /// 画面生成時に選択済みの役割で広告または探索を開始します。
  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  /// ロビーに引き継いだ場合は広告と探索だけを停止し、それ以外では接続も終了します。
  @override
  void dispose() {
    if (!_navigated) {
      _wsClient?.close();
    }
    if (_navigated) {
      unawaited(_stopScanOnly());
    } else {
      unawaited(_stopAll());
    }
    super.dispose();
  }

  /// 合言葉から導いたサービス識別子を指定し、ホストは広告、参加者は探索を開始します。
  ///
  /// 探索結果はエンドポイントの発見・喪失ごとに一覧へ反映します。
  /// 開始時の例外はエラー表示に渡します。
  Future<void> _start() async {
    if (!mounted) return;

    final serviceId = nearbyServiceId(widget.passphrase);

    if (widget.role == OnlineNearbyRole.host) {
      setState(() {
        _phase = _Phase.waiting;
        _status = 'ホストとして待機中...';
      });

      try {
        await Nearby().startAdvertising(
          widget.name,
          Strategy.P2P_CLUSTER,
          serviceId: serviceId,
          onConnectionInitiated: _onConnectionInitiated,
          onConnectionResult: _onConnectionResult,
          onDisconnected: _onDisconnected,
        );
      } catch (e) {
        _setError('startAdvertising error: $e');
      }
      return;
    }

    setState(() {
      _phase = _Phase.discovering;
      _status = '対戦相手を探しています...';
    });

    try {
      await Nearby().startDiscovery(
        widget.name,
        Strategy.P2P_CLUSTER,
        serviceId: serviceId,
        onEndpointFound: (id, name, serviceId) {
          if (!mounted) return;
          _seenNames[id] = name;
          final idx = _found.indexWhere((e) => e.id == id);
          final ep = _DiscoveredEndpoint(
            id: id,
            name: name,
            serviceId: serviceId,
          );
          setState(() {
            if (idx >= 0) {
              _found[idx] = ep;
            } else {
              _found.add(ep);
            }
          });
        },
        onEndpointLost: (id) {
          if (!mounted) return;
          setState(() {
            _found.removeWhere((e) => e.id == id);
          });
        },
      );
    } catch (e) {
      _setError('対戦準備(権限確認)を実施してください。');
    }
  }

  /// 探索、広告、接続先の順に停止を試み、一つの停止に失敗しても残る停止を試みます。
  Future<void> _stopAll() async {
    try {
      await Nearby().stopDiscovery();
    } catch (_) {}
    try {
      await Nearby().stopAdvertising();
    } catch (_) {}
    try {
      await Nearby().stopAllEndpoints();
    } catch (_) {}
  }

  /// 引き継ぐ接続先を切断せず、探索と広告だけの停止を試みます。
  Future<void> _stopScanOnly() async {
    try {
      await Nearby().stopDiscovery();
    } catch (_) {}
    try {
      await Nearby().stopAdvertising();
    } catch (_) {}
  }

  /// 一覧で選ばれた [ep] に接続を要求し、例外の場合はエラーを表示して探索一覧に戻します。
  Future<void> _requestConnection(_DiscoveredEndpoint ep) async {
    if (!mounted) return;

    setState(() {
      _phase = _Phase.connecting;
      _status = '接続中...';
    });

    try {
      await Nearby().requestConnection(
        widget.name,
        ep.id,
        onConnectionInitiated: _onConnectionInitiated,
        onConnectionResult: _onConnectionResult,
        onDisconnected: _onDisconnected,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.discovering;
        _status = 'requestConnection error: $e';
      });
    }
  }

  /// [id] の接続開始通知を受け、相手の名前を選んでフレーム終了後に承諾の確認を開きます。
  void _onConnectionInitiated(String id, ConnectionInfo info) {
    if (!mounted) return;

    final name = info.endpointName.isNotEmpty
        ? info.endpointName
        : (_seenNames[id] ?? 'Unknown');

    setState(() {
      _status = '対戦準備中: $name';
    });

    if (_acceptDialogShown) return;
    _acceptDialogShown = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_showAcceptDialog(endpointId: id, endpointName: name));
    });
  }

  /// [endpointName] を表示して、[endpointId] との接続を利用者に確認します。
  ///
  /// 承諾しなければ接続要求を拒否して戻ります。承諾時は受信用クライアントを作り、接続承諾を登録します。
  /// その完了と Nearby が通知する接続結果は別々に受け取ります。
  Future<void> _showAcceptDialog({
    required String endpointId,
    required String endpointName,
  }) async {
    final accept = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Text('この相手と対戦しますか？'),
          content: Text('相手: $endpointName'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('いいえ'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('はい'),
            ),
          ],
        );
      },
    );

    if (!mounted) return;

    if (accept != true) {
      try {
        await Nearby().rejectConnection(endpointId);
      } catch (_) {}
      await _stopAll();
      if (!mounted) return;
      Navigator.of(context).pop();
      return;
    }

    final wsClient = NearbyClient.nearby(
      endpointId: endpointId,
      isHost: widget.role == OnlineNearbyRole.host,
    );
    _wsClient = wsClient;

    try {
      await wsClient.acceptNearbyConnection();
    } catch (e) {
      _setError('acceptConnection error: $e');
      return;
    }

    _accepted = true;
    _maybeProceed();
  }

  /// 接続成功なら探索・広告の停止を要求して引き渡しを試み、それ以外はエラーを表示します。
  void _onConnectionResult(String id, Status status) {
    if (!mounted) return;

    if (status == Status.CONNECTED) {
      _connected = true;
      setState(() {
        _phase = _Phase.connected;
        _status = '接続完了';
      });
      unawaited(Nearby().stopAdvertising());
      unawaited(Nearby().stopDiscovery());
      _maybeProceed();
      return;
    }

    setState(() {
      _phase = _Phase.error;
      _status = '接続に失敗しました: $status';
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_showErrorAndExit('接続に失敗しました: $status'));
    });
  }

  /// 切断を受けると通信クライアントを閉じ、この画面がまだ表示されていれば切断を通知して戻ります。
  void _onDisconnected(String id) {
    _wsClient?.close();
    if (!mounted) return;

    setState(() {
      _phase = _Phase.error;
      _status = '切断されました';
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_showErrorAndExit('切断されました'));
    });
  }

  /// 承諾呼び出しの完了と接続成功通知の両方がそろった時点で通信ポートを作り、ロビーへ渡します。
  void _maybeProceed() {
    if (_navigated) return;
    if (!_accepted) return;
    if (!_connected) return;
    final client = _wsClient;
    if (client == null) return;

    _navigated = true;

    final ws = GameServerTransport.fromClient(client);

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OnlineMatchmakingLobbyScreen(
          name: widget.name,
          passphrase: widget.passphrase,
          preconnectedWs: ws,
        ),
      ),
    );
  }

  /// [message] をエラー状態に反映し、フレーム終了後にダイアログを開きます。
  void _setError(String message) {
    if (!mounted) return;
    setState(() {
      _phase = _Phase.error;
      _status = message;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_showErrorAndExit(message));
    });
  }

  /// 参加側が探索中のときだけ、発見した端末を接続先として選べる一覧を表示します。
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    final endpoints = UnmodifiableListView(_found);

    final title = widget.role == OnlineNearbyRole.host ? 'ホスト' : '参加';

    final showList =
        widget.role == OnlineNearbyRole.client && _phase == _Phase.discovering;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              await _stopAll();
              if (mounted) navigator.pop();
            },
            child: const Text('キャンセル'),
          ),
        ],
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: TableBackground(seed: 11)),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: GlassPanel(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(title, style: text.titleLarge),
                        const SizedBox(height: 12),
                        Text(_status, style: text.bodyMedium),
                        const SizedBox(height: 12),
                        if (showList) ...[
                          if (endpoints.isEmpty)
                            Text('対戦相手がいません', style: text.bodySmall),
                          for (final ep in endpoints) ...[
                            const SizedBox(height: 8),
                            FilledButton(
                              onPressed: () => _requestConnection(ep),
                              child: Row(
                                children: [
                                  const Icon(Icons.wifi_tethering_rounded),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      ep.name.isEmpty ? 'Unknown' : ep.name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ] else ...[
                          if (_phase == _Phase.waiting ||
                              _phase == _Phase.connecting)
                            const Center(child: CircularProgressIndicator()),
                        ],
                        const SizedBox(height: 10),
                        Text(
                          '合言葉: ${widget.passphrase}',
                          style: text.bodySmall?.copyWith(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withValues(alpha: 0.65),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 接続エラーを通知し、ダイアログが閉じた後で接続画面を閉じます。
  Future<void> _showErrorAndExit(String message) async {
    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('マッチングを終了しました'),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );

    if (!mounted) return;
    Navigator.of(context).pop();
  }
}
