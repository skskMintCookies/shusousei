// 盤面の各席に対応する枚数表示。山札は閲覧のみとし、捨て札は呼び出し元が渡した操作につなぎます。


import 'package:flutter/material.dart';


/// 一方の席について山札と捨て札の枚数を並べる見出し。
class MatchPanelHeader extends StatelessWidget {
  /// 山札に残っているカードの枚数。
  final int deckSize;
  /// 捨て札に含まれるカードの枚数。
  final int discardSize;
  /// 捨て札の表示を押したときの処理。
  ///
  /// `null` なら枚数の表示だけになります。
  final VoidCallback? onTapDiscard;

  /// 1席分の枚数と、同じ席の捨て札を開く操作を受け取ります。
  const MatchPanelHeader({
    super.key,
    required this.deckSize,
    required this.discardSize,
    required this.onTapDiscard,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Spacer(),
        MiniCountPill(label: 'Deck', value: deckSize),
        const SizedBox(width: 8),
        MiniCountPill(label: 'Discard', value: discardSize, onTap: onTapDiscard),
      ],
    );
  }
}

/// 種別名と枚数をひとまとめに表示するラベル。
class MiniCountPill extends StatelessWidget {
  /// 枚数の種別を示す見出し。
  final String label;
  /// [label] に対応するカードの枚数。
  final int value;
  /// ラベルのタップ時に呼ぶ処理。
  ///
  /// `null` の場合はタップ領域を作りません。
  final VoidCallback? onTap;

  /// 表示する種別名と枚数に、必要ならタップ操作を関連付けます。
  const MiniCountPill({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        color: Colors.black.withValues(alpha: 0.12),
      ),
      child: Text(
        '$label $value',
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
      ),
    );

    if (onTap == null) return child;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: child,
    );
  }
}
