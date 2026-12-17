// 近距離接続の確立後、対戦プロトコルの参加・準備・試合開始を扱うロビー画面です。


import 'dart:async';

import 'package:flutter/material.dart';
import '../../protocol/protocol_types.dart';

import '../../app_config.dart';
import '../../application/ports/game_server_port.dart';
import '../../infrastructure/card_catalog/card_catalog_repository.dart';
import '../../infrastructure/nearby/protocol_messages.dart';
import '../widgets/glass_panel.dart';
import '../widgets/table_background.dart';
import 'online_match_screen.dart';

/// 接続済みの端末を対戦ルームに参加させ、開始済みの状態を受け取ると [OnlineMatchScreen] に引き渡す画面です。
class OnlineMatchmakingLobbyScreen extends StatefulWidget {
  /// 参加要求に含め、対戦画面にも渡す自分の表示名です。
  final String name;
  /// 新規参加時に両者を組み合わせる合言葉です。
  ///
  /// ルーム再利用時は送信しません。
  final String passphrase;

  
  
  /// 新規参加要求の送信に使う、近距離接続画面からの通信ポートです。
  final GameServerPort? preconnectedWs;

  
  /// 無効試合からロビーに戻る際に使うポートです。
  ///
  /// 設定されていれば新規の参加要求を省きます。
  final GameServerPort? existingWs;
  /// 接続を再利用するルームの識別子です。
  final String? existingSessionId;
  /// 再利用する接続に割り当て済みの座席（`A` または `B`）です。
  final String? existingSeat;
  /// 無効試合の通知などに伴って渡された、再利用するルームの自席向け状態です。
  final Map<String, dynamic>? initialState;

  /// [preconnectedWs] で参加を要求するか、[existingWs] がある場合は既存ルームを表示します。
  const OnlineMatchmakingLobbyScreen({
    super.key,
    required this.name,
    required this.passphrase,
    this.preconnectedWs,
    this.existingWs,
    this.existingSessionId,
    this.existingSeat,
    this.initialState,
  });

  /// 無効試合後に [ws]、[seat]、[sessionId] を引き継ぎ、合言葉の再送なしで待機します。
  const OnlineMatchmakingLobbyScreen.reuse({
    super.key,
    required this.name,
    required GameServerPort ws,
    required String sessionId,
    required String seat,
    required this.initialState,
  })  : passphrase = '',
        preconnectedWs = null,
        existingWs = ws,
        existingSessionId = sessionId,
        existingSeat = seat;

  @override
  State<OnlineMatchmakingLobbyScreen> createState() =>
      _OnlineMatchmakingLobbyScreenState();
}

/// サーバーからの待機・入室通知と、端末からの準備通知に対応する表示段階です。
enum _Phase {
  /// 入室の通知を待ち、合言葉を表示する段階です。
  searching,
  /// 自席が割り当てられ、試合開始を待つ段階です。
  found,
  /// この端末が準備通知を送り、開始状態を待つ段階です。
  starting,
}

/// カタログ到着とルーム状態受信を独立に待ち、準備通知と対戦画面への遷移を制御します。
class _OnlineMatchmakingLobbyScreenState
    extends State<OnlineMatchmakingLobbyScreen> {
  GameServerPort? _ws;
  StreamSubscription? _sub;
  /// 対戦画面への引き継ぎが決まり、このロビーで接続を閉じる必要がなくなったかどうかを示します。
  bool _handoffToMatch = false;

  _Phase _phase = _Phase.searching;
  String _status = '対戦相手を探しています...';

  /// 入室通知または再利用引数で確定するルーム識別子です。
  ///
  /// 未確定なら `null` です。
  String? _sessionId;
  /// 入室通知または再利用引数で確定する自席です。
  ///
  /// 未確定なら `null` です。
  String? _seat;
  /// 準備判定と対戦画面の初期表示に使う最新の座席別状態です。
  Map<String, dynamic>? _state;

  /// 自席の準備通知を送信済み、またはサーバーが準備済みと通知したかどうかを示します。
  bool _readySent = false;
  /// 共有カタログの読み込み待ちが正常終了したかどうかを示します。
  bool _catalogReady = false;

  /// カタログの待機を開始し、既存ルームの購読再開か、新規接続からの参加要求を選びます。
  ///
  /// カタログには 12 秒の待ち時間を指定します。読み込み失敗時にこの画面が準備済みになる処理はありません。
  @override
  void initState() {
    super.initState();

    
    unawaited(
      CardCatalogRepository.instance
          .waitUntilLoaded(timeout: const Duration(seconds: 12))
          .then((_) {
        _catalogReady = true;
        _tryAutoReady();
      }),
    );

    if (widget.existingWs != null) {
      _ws = widget.existingWs;
      _sessionId = widget.existingSessionId;
      _seat = widget.existingSeat;
      _state = widget.initialState;
      _phase = _Phase.found;
      _status = '対戦相手が見つかりました';
      _bind(_ws!);
      _tryHandoffToMatch();
      return;
    }

        final preconnected = widget.preconnectedWs;
    if (preconnected == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_showErrorAndExit('接続が確立していません。近距離接続で接続確立後に再度お試しください。'));
      });
      return;
    }

    _matchWithConnectedPort(preconnected);
}

  /// 受信購読を解除し、対戦画面に引き継いでいない接続だけを閉じます。
  @override
  void dispose() {
    _sub?.cancel();
    if (!_handoffToMatch) {
      _ws?.close();
    }
    super.dispose();
  }

  /// [ws] からの応答を先に購読して、合言葉・名前・プロトコル版を含む [MatchRequest] を送ります。
  void _matchWithConnectedPort(GameServerPort ws) {
    _ws = ws;
    _bind(ws);

    
    ws.send(
      MatchRequest(
        passphrase: widget.passphrase,
        name: widget.name,
        clientVersion: AppConfig.matchProtocolVersion,
      ),
    );

    if (!mounted) return;
    setState(() {
      _phase = _Phase.searching;
      _status = '対戦相手を探しています...';
    });
  }

  /// [ws] の待機、入室、準備期限切れ、状態、エラーの各通知を表示と次の操作に変換します。
  ///
  /// 入室通知は座席、状態通知は自席の準備状況とターンを提供します。
  /// 準備期限切れとエラーでは接続を閉じ、ダイアログ終了後にロビーを抜けます。
  void _bind(GameServerPort ws) {
    _sub?.cancel();
    _sub = ws.messages.listen((msg) {
      final type = msg.type;

      if (type == OutgoingTypes.error) {
        final message = (msg.payload['message'] ?? msg.raw['message'] ?? '')
            .toString();
        if (!mounted) return;

        
        setState(() {
          _status = 'エラー: $message';
        });
        _ws?.close();
        _showErrorAndExit(message);
        return;
      }

      if (type == OutgoingTypes.matchWaiting) {
        if (!mounted) return;
        setState(() {
          _phase = _Phase.searching;
          _status = '対戦相手を探しています...';
        });
        return;
      }

      if (type == OutgoingTypes.sessionJoined) {
        if (!mounted) return;
        setState(() {
          _sessionId = (msg.raw['sessionId'] ?? msg.payload['sessionId'])
              as String?;

          // 座席は文字列のほか、seat または player を含むマップとして受け取った場合も読み取ります。
          final player = msg.raw['player'] ?? msg.payload['player'];
          if (player is String) {
            _seat = player;
          } else if (player is Map) {
            final seat = player['seat'] ?? player['player'];
            _seat = seat?.toString();
          }

          _phase = _Phase.found;
          _status = '対戦相手が見つかりました';
        });

        
        _tryAutoReady();
        return;
      }

      if (type == OutgoingTypes.readyWaitExpired) {
        if (!mounted) return;
        
        _ws?.close();
        _showErrorAndExit('相手の準備が完了しなかったため、マッチングを終了しました。');
        return;
      }

      if (type == OutgoingTypes.state) {
        if (!mounted) return;
        setState(() => _state = msg.payload);
        _tryAutoReady();
        _tryHandoffToMatch();
        return;
      }
    });
  }

  /// 自席・接続・カタログ・ルーム状態がそろい、自席が接続中かつ未準備なら [ReadyRequest] を一度だけ送ります。
  ///
  /// 自席の `connected` が省略された場合は接続中と扱います。すでに準備済みなら再送しません。
  void _tryAutoReady() {
    if (_readySent) return;
    final ws = _ws;
    if (ws == null) return;
    if (_seat == null) return;
    if (!_catalogReady) return;

    
    final st = _state;
    if (st == null) return;

    final players = (st['players'] as Map?)?.cast<String, dynamic>();
    final my = (_seat != null) ? (players?[_seat] as Map?)?.cast<String, dynamic>() : null;
    final myReady = (my?['ready'] == true);
    final myConnected = ((my?['connected'] ?? true) == true);

    
    if (!myConnected) return;
    if (myReady) {
      _readySent = true;
      return;
    }

    ws.send(const ReadyRequest());
    _readySent = true;

    if (!mounted) return;
    setState(() {
      _phase = _Phase.starting;
      _status = '試合開始...';
    });
  }

  /// 正のターン番号、接続、ルーム識別子、自席がそろうと、購読を解除して対戦ルートに置き換えます。
  void _tryHandoffToMatch() {
    final turn = (_state?['turn'] as int?) ?? 0;
    if (turn <= 0) return;
    if (_ws == null || _seat == null || _sessionId == null) {
      return;
    }
    if (!mounted) return;

    _handoffToMatch = true;
    _sub?.cancel();
    _sub = null;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OnlineMatchScreen(
          ws: _ws!,
          seat: _seat!,
          sessionId: _sessionId!,
          name: widget.name,
          initialState: _state,
        ),
      ),
    );
  }

  /// 戻る操作では退出通知を試みて接続を閉じ、画面を閉じることを許可します。
  ///
  /// 退出通知や切断の完了は待ちません。
  Future<bool> _onWillPop() async {
    
    try {
      _ws?.send(const LeaveRequest());
    } catch (_) {
      
    }
    _ws?.close();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    final showSpinner =
        _phase == _Phase.searching || _phase == _Phase.starting;

    String title;
    switch (_phase) {
      case _Phase.searching:
        title = '対戦相手を探しています';
        break;
      case _Phase.found:
        title = '対戦相手が見つかりました';
        break;
      case _Phase.starting:
        title = '試合開始';
        break;
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) {
          return;
        }
        final navigator = Navigator.of(context);
        final ok = await _onWillPop();
        if (!mounted) {
          return;
        }
        if (ok) {
          navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('マッチング'),
          actions: [
            TextButton(
              onPressed: () async {
                final navigator = Navigator.of(context);
                final ok = await _onWillPop();
                if (ok && mounted) {
                  if (navigator.canPop()) {
                    navigator.pop();
                  }
                }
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
                          if (_phase == _Phase.searching) ...[
                            const SizedBox(height: 10),
                            Text(
                              '合言葉: ${widget.passphrase}',
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ],
                          const SizedBox(height: 18),
                          if (showSpinner) ...[
                            const Center(child: CircularProgressIndicator()),
                            const SizedBox(height: 14),
                          ] else ...[
                            FilledButton.icon(
                              onPressed: null,
                              icon: const Icon(Icons.check_circle_rounded),
                              label: const Text('準備中...'),
                            ),
                            const SizedBox(height: 10),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// [message] をダイアログに表示し、閉じた後もロビーが残っていれば前の画面に戻ります。
  Future<void> _showErrorAndExit(String message) async {
    if (!mounted) return;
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
