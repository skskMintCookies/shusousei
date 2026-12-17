// 対戦中の手札操作領域。盤面の現在の配置と期限を読み取り、選択・ドラッグ・確定を対戦コントローラーへ渡します。
import 'package:flutter/material.dart';

import '../../../../domain/value_objects/slot.dart';
import '../../online_match_controller.dart';

import '../../../widgets/hand_row.dart';

/// ターンの残り秒数、配置の確定ボタン、選択可能な手札を表示します。
class HandSelectArea extends StatelessWidget {
  /// 配置先、手札の選択、残り時間、および確定要求を扱う対戦コントローラー。
  final OnlineMatchController controller;
  /// この画面に表示する手札のカードID列。
  ///
  /// 枠に配置済みのIDも手札に残して表示します。
  final List<String> hand;
  /// 自分の配置が確定済みかどうか。
  ///
  /// 真なら確定ボタンを無効にして状態を表示します。
  final bool mySubmitted;

  /// 表示用の手札とサーバーの確定状態を組み合わせます。
  const HandSelectArea({
    super.key,
    required this.controller,
    required this.hand,
    required this.mySubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final locked = controller.selectionLocked;

    final picked = {
      controller.mySlots[Slot.left],
      controller.mySlots[Slot.mid],
      controller.mySlots[Slot.right],
    }.whereType<String>().toList();

    // 期限未受信時と残り0秒を区別し、期限があり残り5秒以下の場合だけ表示色を変えます。
    final hasTurnDeadline = controller.turnExpiresAtMs != null;
    final turnRemainingLabel = hasTurnDeadline
        ? '${controller.turnRemainingSec}s'
        : '--';
    final isHurry = hasTurnDeadline && controller.turnRemainingSec <= 5;

    void onTapHandCard(String id) {
      if (locked) return;
      controller.onTapHandCard(id);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.timer_outlined, size: 18),
            const SizedBox(width: 6),
            Text(
              '残り $turnRemainingLabel',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: isHurry ? scheme.error : scheme.onSurface,
              ),
            ),
            const Spacer(),
            if (mySubmitted) ...[
              const Icon(Icons.check_rounded, size: 18),
              const SizedBox(width: 4),
              const Text('確定済み', style: TextStyle(fontWeight: FontWeight.w800)),
            ],
          ],
        ),
        // 3枠にカードがそろい、未確定かつ編集可能な間だけ確定要求を送れます。
        FilledButton.icon(
          onPressed:
              (!mySubmitted &&
                  !locked &&
                  controller.mySlots[Slot.left] != null &&
                  controller.mySlots[Slot.mid] != null &&
                  controller.mySlots[Slot.right] != null)
              ? controller.submit
              : null,
          icon: const Icon(Icons.send_rounded),
          label: const Text('確定'),
        ),
        const Divider(height: 16),
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,

            child: HandRow(
              hand: hand,
              picked: picked.toSet(),
              enabled: !locked,
              selectedId: controller.selectedHandCardId,
              onTap: onTapHandCard,
              onDragStarted: (id) {
                if (locked) return;
                controller.setSelectedHandCardId(id);
              },
              onDragEnded: (_) {
                if (locked) return;
                controller.setSelectedHandCardId(null);
              },
            ),
          ),
        ),
      ],
    );
  }
}
