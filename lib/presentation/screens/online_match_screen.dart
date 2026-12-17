// ロビーから受け取った接続に対戦画面の生存期間を対応付け、画面操作と BGM を管理します。


import 'dart:async';

import 'package:flutter/material.dart';

import '../../application/ports/game_server_port.dart';
import '../../shared/audio/bgm_manager.dart';
import 'online_home_screen.dart';
import 'online_matchmaking_lobby_screen.dart';
import 'online_match_controller.dart';
import 'online_match_view.dart';


/// ロビーの接続と座席を引き継ぎ、[OnlineMatchView] を対戦状態の変化に合わせて再構築する画面です。
class OnlineMatchScreen extends StatefulWidget {
  /// 自席の名前を受信できないときにも表示する、入力画面で確定した名前です。
  final String name;
  /// ロビーで割り当てられたルームの識別子です。
  final String sessionId;
  /// 自分に割り当てられた席を表す通信上の値（`A` または `B`）です。
  final String seat;
  /// ロビーで使用していた通信ポートです。
  ///
  /// 新しい接続は作成しません。
  final GameServerPort ws;
  /// ロビーが最後に受け取った自席向けの状態です。
  ///
  /// `null` の場合は受信まで盤面を表示しません。
  final Map<String, dynamic>? initialState;

  /// 既存の [ws] と [initialState] を使って対戦を開始します。
  const OnlineMatchScreen({
    super.key,
    required this.name,
    required this.sessionId,
    required this.seat,
    required this.ws,
    required this.initialState,
  });

  @override
  State<OnlineMatchScreen> createState() => _OnlineMatchScreenState();
}

/// 継続的な盤面更新はリスナーに、通知や画面遷移はイベント購読に分けて受け取ります。
class _OnlineMatchScreenState extends State<OnlineMatchScreen> {
  late final OnlineMatchController _controller;
  /// 画面を開いている間だけ受け取る通知・遷移要求の購読です。
  StreamSubscription<OnlineMatchUiEvent>? _eventSub;
  /// この画面からの遷移をすでに開始したかどうかを示します。
  bool _navigating = false;

  /// 対戦 BGM への切り替えを要求し、画面イベントを購読してからコントローラーを起動します。
  @override
  void initState() {
    super.initState();
    BgmManager.instance.playBattle();

    _controller = OnlineMatchController(
      name: widget.name,
      sessionId: widget.sessionId,
      seat: widget.seat,
      ws: widget.ws,
      initialState: widget.initialState,
    );

    _eventSub = _controller.uiEvents.listen(_handleUiEvent);
    unawaited(_controller.start());
  }

  /// イベント購読と対戦状態を破棄し、タイトル BGM への切り替えを要求します。
  @override
  void dispose() {
    _eventSub?.cancel();
    _eventSub = null;
    _controller.dispose();
    BgmManager.instance.playTitle();
    super.dispose();
  }

  /// [e] をフレーム描画後に処理し、取り外された画面では通知も遷移も行いません。
  ///
  /// 終了時は直前のルートに戻り、戻り先がなければ入力画面を開きます。
  /// 無効試合では接続を閉じずにロビーへ引き渡し、対戦ルートを置き換えます。
  void _handleUiEvent(OnlineMatchUiEvent e) {
    if (!mounted) return;

    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      switch (e.type) {
        case OnlineMatchUiEventType.snackBar:
          final msg = e.message;
          if (msg == null || msg.isEmpty) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg)),
          );
          return;

        case OnlineMatchUiEventType.navigateHome:
          if (_navigating) return;
          _navigating = true;
          
          
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          } else {
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const OnlineHomeScreen()),
              (route) => false,
            );
          }
          return;

        case OnlineMatchUiEventType.navigateLobby:
          if (_navigating) return;
          _navigating = true;

          final ws = _controller.handoffSocket();
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => OnlineMatchmakingLobbyScreen.reuse(
                name: widget.name,
                ws: ws,
                sessionId: widget.sessionId,
                seat: widget.seat,
                initialState: e.lobbyState,
              ),
            ),
          );
          return;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return OnlineMatchView(controller: _controller);
      },
    );
  }
}
