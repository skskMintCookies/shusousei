// 対戦画面の盤面表示。席別の選択情報とコントローラーの公開進行を、カード、勝敗バッジ、捨て札の表示に結び付けます。


import 'package:flutter/material.dart';
import '../online_match_animation_constants.dart';

import '../../../../shared/map_read.dart';

import '../../../../domain/value_objects/slot.dart';
import '../../../../domain/value_objects/slot_result.dart';

import '../../online_match_controller.dart';

import '../../../widgets/card_slot.dart';
import '../../../widgets/flip_card.dart';
import '../../../widgets/glass_panel.dart';
import '../../../widgets/outcome_animation.dart';

import 'discard_dialog.dart';
import 'match_panel_header.dart';


/// 相手と自分の各3枠を上下に並べ、その間に自分から見た枠ごとの勝敗を表示します。
///
/// 勝敗は計算せず、[controller] が通知した結果と公開段階を使用します。
/// 配置操作と反転完了の通知も同じコントローラーに返します。
class BoardRows extends StatelessWidget {
  /// 両席のカードID、公開中の枠と勝敗、および自分の配置操作の受け渡し先。
  final OnlineMatchController controller;

  
  /// 受信状態の `selections`。
  ///
  /// 相手の席の `draft` から各枠にカードが置かれたかを読み取ります。
  final Map<String, dynamic> selections;

  /// 相手の席を示す `A` または `B`。
  ///
  /// 捨て札を開く際にも同じ席を指定します。
  final String oppSeat;
  /// 自分の山札の残り枚数。
  final int myDeckSize;
  /// 自分の捨て札の枚数。
  final int myDiscardSize;
  /// 相手の山札の残り枚数。
  final int oppDeckSize;
  /// 相手の捨て札の枚数。
  final int oppDiscardSize;

  
  /// 自分の配置がサーバー上で確定済みかどうか。
  ///
  /// 確定後の自分の枠では配置操作を受け付けません。
  final bool mySubmitted;

  /// 対戦画面から両席の枚数と選択状態を受け取って盤面を構成します。
  const BoardRows({
    super.key,
    required this.controller,
    required this.selections,
    required this.oppSeat,
    required this.myDeckSize,
    required this.myDiscardSize,
    required this.oppDeckSize,
    required this.oppDiscardSize,
    required this.mySubmitted,
  });

  /// 自分から見た [r] を相手のカードに付ける勝敗へ換算し、引き分けは維持します。
  SlotResult _invert(SlotResult r) {
    switch (r) {
      case SlotResult.win:
        return SlotResult.lose;
      case SlotResult.lose:
        return SlotResult.win;
      case SlotResult.draw:
        return SlotResult.draw;
    }
  }

  /// 公開中のカードに、当該枠の結果と再生番号に対応する勝敗演出を重ねます。
  ///
  /// カードまたは結果がまだなければ [child] をそのまま返します。
  /// [isEnemy] が真なら勝敗を相手視点に反転し、バッジが表示対象になってから演出を有効にします。
  Widget _wrapWithOutcomeAnimation(
    Slot slot, {
    required bool hasCard,
    required bool isEnemy,
    required Widget child,
  }) {
    if (!controller.isRevealing) return child;

    
    if (!hasCard) return child;
    final res = controller.mySlotResults;
    if (res == null || slot.index >= res.length) return child;

    final r = res[slot.index];
    final showBadge = controller.resultBadgeVisible.contains(slot);

    
    final toShow = isEnemy ? _invert(r) : r;

    
    final outcomeSeq = controller.outcomeAnimSeqBySlot[slot] ?? 0;

    return OutcomeAnimatedCard(
      key: ValueKey('outcome-$isEnemy-${slot.name}-${controller.revealFlowId}'),
      result: toShow,
      play: hasCard && showBadge,
      seq: outcomeSeq,
      child: child,
    );
  }

  /// カードIDの有無、席、公開段階から、空き枠・裏面・反転中・表面を選びます。
  ///
  /// 相手のIDが未公開でも [occupied] が真なら裏面を表示します。
  /// 反転するのは公開処理の対象枠だけで、完了時には [slot] と再生番号を返します。
  Widget _buildCardSlot(
    Slot slot, {
    required String? cardId,
    required bool isEnemy,
    bool occupied = false,
  }) {
    
    final hasCard = (cardId != null && cardId.isNotEmpty);

    late final Widget built;

    if (!hasCard) {
      if (isEnemy) {
        if (!occupied) {
          built = const CardSlot(cardId: null, faceDown: true);
        } else {
          built = const CardSlot(
            cardId: null,
            faceDown: true,
            occupiedWhenUnknown: true,
          );
        }
      } else {
        built = const CardSlot(cardId: null, faceDown: false);
      }
    } else if (!controller.isRevealing ||
        controller.revealedSlots.contains(slot)) {
      built = CardSlot(cardId: cardId, faceDown: false);
    } else if (controller.activeRevealSlot == slot) {
      built = FlipCard(
        play: true,
        revealSeq: controller.revealSeq,
        
        duration: kOnlineMatchFlipCardDuration,
        back: CardSlot(cardId: cardId, faceDown: true),
        front: CardSlot(cardId: cardId, faceDown: false),
        onCompleted: (seq) => controller.onFlipCompleted(slot, seq),
      );
    } else {
      built = CardSlot(cardId: cardId, faceDown: true);
    }

    return _wrapWithOutcomeAnimation(
      slot,
      hasCard: hasCard,
      isEnemy: isEnemy,
      child: built,
    );
  }

  /// 相手の配置の有無と、公開されていればそのカードIDを使って相手の枠を組み立てます。
  Widget _buildEnemyCardSlot(
    Slot slot, {
    required String? cardId,
    required bool occupied,
  }) {
    
    return _buildCardSlot(
      slot,
      cardId: cardId,
      isEnemy: true,
      occupied: occupied,
    );
  }

  
  /// 自分が配置したカードを表示し、未配置の枠は空き枠として描きます。
  Widget _buildMyCardSlot(Slot slot, {required String? cardId}) {
    return _buildCardSlot(slot, cardId: cardId, isEnemy: false);
  }

  /// 各枠の公開後に、自分視点の勝敗アイコンを同じ列へ表示します。
  ///
  /// 未公開時もアイコンの場所を確保し、公開処理ごとのキーで表示を切り替えます。
  Widget _resultBadgeRow() {
    const maxCardWidth = 96.0;
    const badgeSize = 28.0;
    const badgeAreaHeight = 38.0;

    Widget badgeFor(Slot slot) {
      final i = slot.index;
      final visible = controller.resultBadgeVisible.contains(slot);
      final res = controller.mySlotResults;
      final r = (res == null) ? null : res[i];

      final badge = Container(
        
        width: badgeSize,
        height: badgeSize,

        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.black.withValues(alpha: 0.24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: Center(
          child: r == null
              ? const SizedBox.shrink()
              : Icon(slotResultToIconData(r), size: 20, color: Colors.white),
        ),
      );

      
      final empty = SizedBox(
        key: ValueKey('resultBadgeEmpty-$i'),
        width: badgeSize,
        height: badgeSize,
      );
      final shown = KeyedSubtree(
        key: ValueKey('resultBadge-$i-${controller.revealFlowId}'),
        child: badge,
      );

      return Align(
        alignment: Alignment.center,
        child: AnimatedSwitcher(
          duration: kOnlineMatchResultBadgeSwitchDuration,
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeOut,
          transitionBuilder: (child, anim) {
            final a = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
            final scale = Tween<double>(begin: kOnlineMatchResultBadgeScaleBegin, end: 1.0).animate(a);
            return FadeTransition(
              opacity: anim,
              child: ScaleTransition(scale: scale, child: child),
            );
          },
          child: (visible) ? shown : empty,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth / 3.0).clamp(0.0, maxCardWidth);

        return SizedBox(
          height: badgeAreaHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: Slot.values
                  .map(
                    (slot) => Expanded(
                      child: Center(
                        child: SizedBox(
                          width: cardWidth,
                          child: Center(child: badgeFor(slot)),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        );
      },
    );
  }

  /// 指定した席のカードを [Slot] の列挙順に並べ、自分の未確定かつ編集可能な枠だけに操作を割り当てます。
  Widget _openRow(BuildContext context, {required bool isEnemy}) {
    final ids = isEnemy ? controller.oppSlots : controller.mySlots;

    // 相手のドラフトで届くのは占有状態であり、カードIDではありません。
    final oppSel = selections.m(oppSeat);
    final oppDraft = oppSel.m('draft');

    final enemyOccupied = <Slot, bool>{
      Slot.left: oppDraft.b('L'),
      Slot.mid: oppDraft.b('M'),
      Slot.right: oppDraft.b('R'),
    };

    final locked = mySubmitted || controller.selectionLocked;

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalW = constraints.maxWidth;
        final cardW = (totalW / 3.0).clamp(0.0, 96.0);

        
        
        const cardAspect = 1.4; 
        final cardH = cardW * cardAspect;

        return Row(
          children: Slot.values.map((slot) {
            final id = ids[slot];
            final card = isEnemy
                ? _buildEnemyCardSlot(
                    slot,
                    cardId: id,
                    occupied: enemyOccupied[slot] ?? false,
                  )
                : _buildMyCardSlot(slot, cardId: id);

            final cell = SizedBox(
              width: cardW,
              height: cardH,
              child: Center(
                child: SizedBox(width: cardW, height: cardH, child: card),
              ),
            );

            if (isEnemy || locked) {
              return Expanded(child: Center(child: cell));
            }

            // ドロップは空き枠だけが対象です。タップでは配置済みカードを外すか、選択中の手札を空き枠へ置きます。
            return Expanded(
              child: Center(
                child: DragTarget<String>(
                  onWillAcceptWithDetails: (details) {
                    return (id == null);
                  },
                  onAcceptWithDetails: (details) {
                    if (id != null) controller.clearMySlot(slot);
                    controller.setMySlot(slot, details.data);
                  },
                  builder: (context, candidateData, rejectedData) {
                    final hovering = candidateData.isNotEmpty;
                    final borderColor = hovering
                        ? Theme.of(context).colorScheme.secondary
                        : Colors.white.withValues(alpha: 0.08);

                    return GestureDetector(
                      onTap: () {
                        if (controller.selectionLocked) return;
                        if (id != null) {
                          controller.clearMySlot(slot);
                        } else if (controller.selectedHandCardId != null) {
                          controller.setMySlot(
                            slot,
                            controller.selectedHandCardId!,
                          );
                        }
                      },
                      child: Container(
                        width: cardW,
                        height: cardH,
                        decoration: BoxDecoration(
                          border: Border.all(color: borderColor, width: 2),
                        ),
                        child: Center(child: card),
                      ),
                    );
                  },
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        GlassPanel(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MatchPanelHeader(
                deckSize: oppDeckSize,
                discardSize: oppDiscardSize,
                onTapDiscard: () => showDiscardDialog(
                  context,
                  controller: controller,
                  seat: oppSeat,
                ),
              ),
              _openRow(context, isEnemy: true),
            ],
          ),
        ),
        _resultBadgeRow(),
        GlassPanel(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          tint: Theme.of(context).colorScheme.primaryContainer,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MatchPanelHeader(
                deckSize: myDeckSize,
                discardSize: myDiscardSize,
                onTapDiscard: () => showDiscardDialog(
                  context,
                  controller: controller,
                  seat: controller.seat,
                ),
              ),
              _openRow(context, isEnemy: false),
            ],
          ),
        ),
      ],
    );
  }
}