// 盤面に重ねるライフ表示。対戦画面が決めた表示値をそのまま使い、勝敗判定やライフ更新は行いません。


import 'package:flutter/material.dart';

import '../../../widgets/glass_panel.dart';

/// 相手の名前とライフを左上に、自分の名前とライフを右下に表示します。
class LifeOverlays extends StatelessWidget {
  /// 自分の表示用ライフ。
  ///
  /// カード公開に合わせた途中値を含みます。
  final int myLife;
  /// 相手の表示用ライフ。
  ///
  /// カード公開に合わせた途中値を含みます。
  final int oppLife;
  /// 自分のライフに添える表示名。
  final String myName;
  /// 相手のライフに添える表示名。
  final String oppName;

  /// 同一時点の両席の表示名とライフを受け取ります。
  const LifeOverlays({
    super.key,
    required this.myLife,
    required this.oppLife,
    required this.myName,
    required this.oppName,
  });

  
  /// 席の別をハートの形で示し、[title] と表示用に変換された [life] をひとまとめに描きます。
  Widget _lifeCard({required bool isSelf, required String title, required String life}) {
    return GlassPanel(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      borderRadius: BorderRadius.circular(999),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isSelf ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            size: 18,
          ),
          const SizedBox(width: 8),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(width: 10),
          Text(
            life,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: 8,
          left: 8,
          child: _lifeCard(isSelf: false, title: oppName, life: oppLife.toString()),
        ),
        Positioned(
          bottom: 8,
          right: 8,
          child: _lifeCard(isSelf: true, title: myName, life: myLife.toString()),
        ),
      ],
    );
  }
}
