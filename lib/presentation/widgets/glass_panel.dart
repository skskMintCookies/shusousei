// 画面上の操作領域・盤面・ライフ表示に使う共通パネル。背後をぼかしてから半透明の面に内容を配置します。


import 'dart:ui';

import 'package:flutter/material.dart';


/// 角丸の範囲内で背後をぼかし、濃淡のある半透明の下地に子を載せます。
class GlassPanel extends StatelessWidget {
  
  /// ぼかす背景ではなく、パネルの前面に置く内容。
  final Widget child;

  
  /// パネルの内縁と [child] の間隔。
  final EdgeInsetsGeometry padding;

  
  /// 背景フィルターの切り抜きと装飾に共通の角丸。
  final BorderRadiusGeometry borderRadius;

  
  /// 背景に適用するガウスぼかしの標準偏差。
  ///
  /// 水平・垂直に同じ値を使います。
  final double blur;

  
  /// 半透明グラデーションの基準色。
  ///
  /// `null` ならテーマの `surfaceContainerHighest` を使います。
  final Color? tint;

  
  /// 前面に置く [child] と、下地の形・色・ぼかしを指定します。
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.blur = 14,
    this.tint,
  });

  
  @override
  Widget build(BuildContext context) {
    
    final scheme = Theme.of(context).colorScheme;

    
    final baseTint = tint ?? scheme.surfaceContainerHighest;

    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                baseTint.withValues(
                  alpha: 0.55,
                ),
                baseTint.withValues(
                  alpha: 0.28,
                ),
              ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.10),
              width: 1,
            ),
          ),
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
  }
}
