// タイトル・接続準備・対戦画面で共用する卓上背景。画像ファイルではなく、種から決めた光点と濃淡を描画します。


import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 指定した種を使って光点を配置する、操作を持たない画面背景。
class TableBackground extends StatelessWidget {
  
  
  /// 光点の位置・色・大きさを決める乱数の種。
  ///
  /// 同じ種では同じ相対配置を使います。
  final int seed;

  /// 画面または対戦セッションに対応する乱数の種を指定します。
  const TableBackground({super.key, required this.seed});

  @override
  Widget build(BuildContext context) {
    
    return RepaintBoundary(
      
      child: CustomPaint(painter: _TableBackgroundPainter(seed: seed)),
    );
  }
}

/// 基底色、中央の光、散らした光点、周辺の陰影を順にキャンバスに重ねます。
class _TableBackgroundPainter extends CustomPainter {
  /// 描画内容の生成と再描画判定に使う種。
  final int seed;

  
  /// ペインターの構築時に種から生成し、描画時は領域の寸法に換算する光点群。
  late final List<_Bokeh> _bokeh;

  /// 指定の種で光点の相対位置と色を1回決めます。
  _TableBackgroundPainter({required this.seed}) {
    
    final rnd = math.Random(seed);

    
    
    _bokeh = List.generate(14, (_) {
      
      final x = rnd.nextDouble();
      final y = rnd.nextDouble();

      
      
      
      
      final r = 0.06 + rnd.nextDouble() * 0.16;

      
      final t = rnd.nextDouble();

      
      final opacity = 0.04 + rnd.nextDouble() * 0.06;

      return _Bokeh(x: x, y: y, radius: r, t: t, opacity: opacity);
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    
    final rect = Offset.zero & size;

    
    final base = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF2A1A12), Color(0xFF140E0A)],
      ).createShader(rect);
    canvas.drawRect(rect, base);

    
    
    
    final centerGlow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.0, -0.1),
        radius: 1.15,
        colors: [Colors.white.withValues(alpha: 0.08), Colors.transparent],
      ).createShader(rect);
    canvas.drawRect(rect, centerGlow);

    
    for (final b in _bokeh) {
      
      final cx = b.x * size.width;
      final cy = b.y * size.height;

      
      final radius = b.radius * math.min(size.width, size.height);

      
      
      final c1 = Color.lerp(
        const Color(0xFFB68B2D),
        const Color(0xFF7A5CCB),
        b.t,
      )!.withValues(alpha: b.opacity);

      
      final c2 = Colors.transparent;

      final p = Paint()
        ..shader = RadialGradient(
          colors: [c1, c2],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: radius));
      canvas.drawCircle(Offset(cx, cy), radius, p);
    }

    
    
    final vignette = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.0, 0.0),
        radius: 1.25,
        colors: [Colors.transparent, Colors.black.withValues(alpha: 0.35)],
        stops: const [0.55, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, vignette);
  }

  /// 以前の描画設定と乱数の種が異なる場合に再描画を要求します。
  @override
  bool shouldRepaint(covariant _TableBackgroundPainter oldDelegate) {
    
    return oldDelegate.seed != seed;
  }
}

/// 背景の大きさに依存せず保持する光点1個の描画条件。
class _Bokeh {
  
  /// 描画幅に対する中心のX位置（0以上1未満）。
  final double x;

  
  /// 描画高さに対する中心のY位置（0以上1未満）。
  final double y;

  
  /// 描画領域の短辺に掛ける半径の比率。
  final double radius;

  
  /// 金色と紫色の補間比率（0以上1未満）。
  final double t;

  
  /// 光点の中心色に適用する不透明度。
  final double opacity;

  const _Bokeh({
    required this.x,
    required this.y,
    required this.radius,
    required this.t,
    required this.opacity,
  });
}
