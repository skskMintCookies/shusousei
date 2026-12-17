// 対戦画面の表示層です。サーバーが配信した座席別の状態と、コントローラーの演出用状態を同じ盤面に組み合わせます。


import 'package:flutter/material.dart';

import '../../shared/map_read.dart';

import '../widgets/glass_panel.dart';
import '../widgets/playmat_frame.dart';
import '../widgets/settings_modal.dart';
import '../widgets/table_background.dart';

import 'online_match_controller.dart';

import 'online_match/widgets/board_rows.dart';
import 'online_match/widgets/finished_area.dart';
import 'online_match/widgets/hand_select_area.dart';
import 'online_match/widgets/life_overlays.dart';
import 'online_match/widgets/match_result_cinematic_overlay.dart';
import 'online_match/widgets/turn_reveal_cut_in_overlay.dart';

/// 双方の盤面・ライフと、自席の手札または試合結果を配置するビューです。
class OnlineMatchView extends StatefulWidget {
  /// 盤面入力の送信先であり、公開演出・残り時間・表示用手札の参照元です。
  final OnlineMatchController controller;

  /// 親画面が所有する [controller] を表示に使用します。
  const OnlineMatchView({
    super.key,
    required this.controller,
  });

  @override
  State<OnlineMatchView> createState() => _OnlineMatchViewState();
}

/// 対戦の状態は親から受け取り、結果演出中の操作抑止だけをビューに保持します。
class _OnlineMatchViewState extends State<OnlineMatchView> {
  /// 試合結果の全画面演出が有効で、次へ進む操作と設定ボタンを抑止するかどうかを示します。
  bool _cinematicActive = false;

  /// 結果演出から通知された [active] の変化を操作領域に反映します。
  void _setCinematicActive(bool active) {
    if (_cinematicActive == active) return;
    setState(() => _cinematicActive = active);
  }

  /// 座席別の状態を受け取り、カタログにカードが一枚以上あれば盤面を表示します。
  ///
  /// それまで待機表示を出します。試合終了が確定しても、結果を表示するタイミングは
  /// [OnlineMatchController.uiFinished] に従います。
  @override
  Widget build(BuildContext context) {
    
    final controller = widget.controller;
    final s = controller.state;
    if (s == null || controller.cards.isEmpty) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // サーバー上の終了と公開演出側の終了条件がそろってから、手札を結果表示に置き換えます。
    final finishedFromServer = s.b('finished');
    final finished = finishedFromServer && controller.uiFinished;
    final winner = s['winner'];
    final maxMatches = s.iOrNull('maxMatches');

    // 再戦要求は受信状態の値を参照しますが、終了パネルには再戦要求を送るボタンはありません。
    final rematch = s.m('rematch');
    final rematchRequested = rematch.m('requested');
    final rematchAvailable = rematch.b('available', true);

    final players = s.m('players');
    final me = players.m(controller.seat);

    final oppSeat = (controller.seat == 'A') ? 'B' : 'A';
    final opp = players.m(oppSeat);

    final myHand = controller.myHandUi;
    final myDeckSize = me.i('deckSize');
    final oppDeckSize = opp.i('deckSize');

    final myDiscardSize = me.l('discard').length;
    final oppDiscardSize = opp.l('discard').length;

    // 公開中はライフをスロットごとに見せるため、受信直後の確定値より演出用の値を優先します。
    final myLife = controller.displayLifeForSeat(controller.seat) ?? me.i('life');
    final oppLife = controller.displayLifeForSeat(oppSeat) ?? opp.i('life');

    final myRequested = rematchRequested.b(controller.seat);
    final oppRequested = rematchRequested.b(oppSeat);

    final selections = s.m('selections');
    final mySel = selections.m(controller.seat);
    // 提出済みの表示と確定ボタンの無効化には、クライアントの送信直後ではなくサーバーの提出状態を使います。
    final mySubmitted = mySel.b('submitted');

    final seed = int.tryParse(controller.sessionId) ?? controller.sessionId.hashCode;

    return Scaffold(
      
      body: Stack(
        children: [
          Positioned.fill(child: TableBackground(seed: seed)),
          SafeArea(
            child: Stack(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    const minTopHeight = 400.0;
                    final desiredBottom = constraints.maxHeight * 0.35;
                    // 手札・結果に割り当てる高さを決め、残りの高さを盤面に渡します。
                    final maxBottom = (constraints.maxHeight - minTopHeight)
                        .clamp(180.0, 360.0)
                        .toDouble();
                    final bottomHeight =
                        desiredBottom.clamp(180.0, maxBottom).toDouble();

                    return Column(
                      children: [
                        Expanded(
                          child: PlaymatFrame(
                            child: LayoutBuilder(
                              builder: (context, inner) {
                                return Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.center,
                                    child: SizedBox(
                                      width: inner.maxWidth,
                                      height: inner.maxHeight,
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          BoardRows(
                                            controller: controller,
                                            selections: selections,
                                            oppSeat: oppSeat,
                                            myDeckSize: myDeckSize,
                                            myDiscardSize: myDiscardSize,
                                            oppDeckSize: oppDeckSize,
                                            oppDiscardSize: oppDiscardSize,
                                            mySubmitted: mySubmitted,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        SizedBox(
                          height: bottomHeight,
                            child: GlassPanel(
                              child: finished
                                  ? FinishedArea(
                                      controller: controller,
                                      winner: winner,
                                      interactionsEnabled: !_cinematicActive,
                                      myRequested: myRequested,
                                      oppRequested: oppRequested,
                                      maxMatches: maxMatches,
                                      gameOverReason:
                                          controller.gameOverReason,
                                    )
                                  : HandSelectArea(
                                      controller: controller,
                                      hand: myHand,
                                      mySubmitted: mySubmitted,
                                    ),
                            ),


                        ),
                      ],
                    );
                  },
                ),

                Positioned.fill(
                  child: IgnorePointer(
                    child: LifeOverlays(
                      myLife: myLife,
                      oppLife: oppLife,
                      myName: controller.myDisplayName,
                      oppName: controller.opponentDisplayName,
                    ),
                  ),
                ),

                
                TurnRevealCutInOverlay(
                  active: controller.isCutIn,
                  flowId: controller.revealFlowId,
                ),

                
                
                
                MatchResultCinematicOverlay(
                  finished: finished,
                  winner: winner,
                  mySeat: controller.seat,
                  onActiveChanged: _setCinematicActive,
                ),

                
                
                Positioned(
                  top: 8,
                  right: 8,
                  child: IgnorePointer(
                    ignoring: _cinematicActive,
                    child: GlassPanel(
                      padding: EdgeInsets.zero,
                      borderRadius: const BorderRadius.all(Radius.circular(999)),
                      child: IconButton(
                        onPressed: () => showSettingsModal(
                          context,
                          onForfeit: controller.requestForfeit,
                          // 結果演出による設定ボタン全体の抑止とは別に、設定シートを開く時点の状態で降参の可否を渡します。
                          forfeitEnabled:
                              !controller.uiFinished &&
                              !controller.forfeitInFlight &&
                              !_cinematicActive &&
                              !controller.isCutIn,
                        ),
                        icon: const Icon(Icons.settings),
                        tooltip: '設定',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
