// ターンのカード公開に先立つカットイン。公開処理の識別子ごとに描画を開始し、表示の終了は親から受け取ります。


import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../widgets/card_assets.dart';
import '../online_match_animation_constants.dart';

/// 対戦画面の上に、カードを公開する合図とカード裏面・光帯・火花の演出を表示します。
///
/// 表示中は盤面へのポインター入力を遮ります。反転開始の時刻や公開順はこの部品では決めません。
class TurnRevealCutInOverlay extends StatefulWidget {
  
  /// カットインを表示するかどうか。
  ///
  /// 偽へ変わると再生と開始待ちを中止します。
  final bool active;

  
  /// コントローラーが発行した公開処理の識別子。
  ///
  /// 同じ表示状態のままでも別の番号なら演出を再開します。
  final int flowId;

  
  /// カットインの再生時間。
  ///
  /// 表示を取り除く時刻は [active] が偽になる時点です。
  final Duration duration;

  /// 現在の公開処理に対する表示指示を受け取ります。
  const TurnRevealCutInOverlay({
    super.key,
    required this.active,
    required this.flowId,
    this.duration = kTurnRevealCutInDuration,
  });

  @override
  State<TurnRevealCutInOverlay> createState() => _TurnRevealCutInOverlayState();
}

/// 親の更新から再生の開始・停止を判定し、1回の演出で使う進捗と火花を保持します。
class _TurnRevealCutInOverlayState extends State<TurnRevealCutInOverlay>
    with SingleTickerProviderStateMixin {
  /// 光帯・火花・ロゴに共通する再生進捗。
  late AnimationController _c;

  
  /// 再生開始ごとに初期位置と速度を作り直す火花。
  final List<_Spark> _sparks = <_Spark>[];

  /// 遅延開始を取り消すための世代番号。
  int _startToken = 0;
  /// 直前の更新で受け取った公開処理の識別子。
  ///
  /// 初期値は未記録を示します。
  int _lastFlowId = -1;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.duration);
  }

  /// 表示開始または有効な公開処理の番号変更で再生を予約し、非表示への変更では進捗をリセットします。
  @override
  void didUpdateWidget(covariant TurnRevealCutInOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.duration != oldWidget.duration) {
      _c.duration = widget.duration;
    }

    if (widget.duration != oldWidget.duration) {
      _c.duration = widget.duration;
    }

    final flowChanged = widget.flowId != _lastFlowId;
    if (flowChanged) {
      _lastFlowId = widget.flowId;
    }

    
    final shouldStart = widget.active && (!oldWidget.active || flowChanged);
    final shouldStop = !widget.active && oldWidget.active;

    if (shouldStop) {
      _startToken += 1;
      _c.stop();
      _c.reset();
      _sparks.clear();
      return;
    }

    if (shouldStart) {
      _startToken += 1;
      final token = _startToken;
      _spawnSparks();
      unawaited(_play(token));
    }
  }

  /// 短い遅延の後、取り付け中で表示指示と [token] が有効なら先頭から再生を開始します。
  ///
  /// この処理の完了は演出の終了を意味しません。
  Future<void> _play(int token) async {
    
    await Future<void>.delayed(kTurnRevealCutInStartDelay);
    if (!mounted) return;
    if (!widget.active) return;
    if (token != _startToken) return;
    _c.forward(from: 0);
  }

  /// 左右の外側から中央方向へ移動する火花の初期条件を、今回の再生用に生成します。
  void _spawnSparks() {
    _sparks.clear();
    final seed = DateTime.now().microsecondsSinceEpoch & 0x7fffffff;
    final rnd = math.Random(seed);

    
    for (var i = 0; i < kTurnRevealCutInSparkCount; i++) {
      final side = rnd.nextBool() ? -1.0 : 1.0;
      final x0 = side * (0.7 + rnd.nextDouble() * 0.35);
      final y0 = -0.25 + rnd.nextDouble() * 0.5;
      final vx = -side * (0.6 + rnd.nextDouble() * 0.9);
      final vy = -0.15 + rnd.nextDouble() * 0.3;
      final spin = (rnd.nextDouble() * 12 - 6);
      final size = 1.8 + rnd.nextDouble() * 3.2;
      _sparks.add(_Spark(x0: x0, y0: y0, vx: vx, vy: vy, spin: spin, size: size));
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return const SizedBox.shrink();

    return Positioned.fill(
      child: AbsorbPointer(
        absorbing: true,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value.clamp(0.0, 1.0);
            final ease = Curves.easeOutCubic.transform(t);

            
            // 冒頭・末尾のフェードを重ね、背景のぼかし、光帯、カード束と文字を同じ進捗に合わせます。
            final fadeIn = (t / 0.12).clamp(0.0, 1.0);
            final fadeOut = (1.0 - ((t - 0.82) / 0.18)).clamp(0.0, 1.0);
            final opacity = (fadeIn * fadeOut).clamp(0.0, 1.0);

            
            final sweep = (Curves.easeInOutCubic.transform(t) * 2.0 - 1.0);

            final blurSigma = 10.0 * opacity;
            final bgDim = 0.78 * opacity;

            
            final titleScale = 0.92 + 0.12 * ease;

            return Stack(
              children: [
                
                Positioned.fill(
                  child: ui.ImageFilter.blur(
                    sigmaX: blurSigma,
                    sigmaY: blurSigma,
                  )
                      
                      .let(
                        (filter) => BackdropFilter(
                          filter: filter,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: const Alignment(0, -0.15),
                                radius: 1.25,
                                colors: [
                                  const Color(0xFF0B1220)
                                      .withValues(alpha: bgDim),
                                  Colors.black.withValues(alpha: bgDim),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                ),

                
                Positioned.fill(
                  child: CustomPaint(
                    painter: _CutInPainter(
                      t01: t,
                      opacity: opacity,
                      sweep: sweep,
                      sparks: _sparks,
                      duration: widget.duration,
                    ),
                  ),
                ),

                
                _SideCardStack(
                  align: Alignment.centerLeft,
                  opacity: opacity,
                  sweep: sweep,
                  direction: 1,
                ),
                _SideCardStack(
                  align: Alignment.centerRight,
                  opacity: opacity,
                  sweep: sweep,
                  direction: -1,
                ),

                
                Center(
                  child: Opacity(
                    opacity: opacity,
                    child: Transform.scale(
                      scale: titleScale,
                      child: const _CutInTitle(),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// カットインの中央に置く見出しと副題。
class _CutInTitle extends StatelessWidget {
  const _CutInTitle();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.onSurface;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '飲み比べ',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 56,
            fontWeight: FontWeight.w900,
            letterSpacing: 3.2,
            color: base,
            shadows: [
              Shadow(
                blurRadius: 28,
                offset: const Offset(0, 12),
                color: Colors.black.withValues(alpha: 0.62),
              ),
              Shadow(
                blurRadius: 22,
                offset: const Offset(0, 0),
                color: const Color(0xFF7EE4FF).withValues(alpha: 0.55),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'カード公開',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            color: base.withValues(alpha: 0.88),
            shadows: [
              Shadow(
                blurRadius: 18,
                offset: const Offset(0, 6),
                color: Colors.black.withValues(alpha: 0.55),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 裏面のカードを3枚重ね、光帯の進行に合わせて左右対称に移動・回転させます。
class _SideCardStack extends StatelessWidget {
  /// カード束を置く左右の基準位置。
  final Alignment align;
  /// フェードを適用する不透明度（0から1）。
  final double opacity;
  /// 光帯の横断位置（−1から1）。
  ///
  /// カード束では0から1の進捗に換算します。
  final double sweep;
  /// 左右の移動・回転を反転する符号。
  ///
  /// 左に置く束は1、右は−1です。
  final int direction;

  const _SideCardStack({
    required this.align,
    required this.opacity,
    required this.sweep,
    required this.direction,
  });

  @override
  Widget build(BuildContext context) {
    final t = ((sweep + 1.0) / 2.0).clamp(0.0, 1.0);
    final slide = Curves.easeOutCubic.transform(t);

    
    final dx = (1.0 - slide) * 120.0 * direction;
    final rot = (-0.10 * direction) * (1.0 - slide);

    return Align(
      alignment: align,
      child: Opacity(
        opacity: (opacity * 0.92).clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(dx, 0),
          child: Transform.rotate(
            angle: rot,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: SizedBox(
                width: 120,
                height: 110,
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      top: 18,
                      child: _CardBackMini(scale: 0.92),
                    ),
                    Positioned(
                      left: 18,
                      top: 9,
                      child: _CardBackMini(scale: 0.96),
                    ),
                    Positioned(
                      left: 36,
                      top: 0,
                      child: _CardBackMini(scale: 1.0),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// カットイン用のカード束を構成する、共通の裏面画像1枚。
class _CardBackMini extends StatelessWidget {
  /// 同じ画像を重ねる際の個別の表示倍率。
  final double scale;
  const _CardBackMini({required this.scale});

  @override
  Widget build(BuildContext context) {
    return Transform.scale(
      scale: scale,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
              blurRadius: 18,
              offset: const Offset(0, 10),
              color: Colors.black.withValues(alpha: 0.35),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(
            CardAssets.back,
            width: 66,
            height: 88,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    );
  }
}

/// 描画のたびに変化させずに保持する火花1本の初期位置、速度、角速度と寸法。
class _Spark {
  /// 横方向の初期位置。
  ///
  /// 中心からの距離を描画幅に対する比で表します。
  final double x0;
  /// 縦方向の初期位置。
  ///
  /// 中心からの距離を描画高さに対する比で表します。
  final double y0;
  /// 経過秒数と描画時の係数から横移動量を求める速度パラメーター。
  final double vx;
  /// 経過秒数と描画時の係数から縦移動量を求める速度パラメーター。
  final double vy;
  /// 回転速度（ラジアン毎秒）。
  final double spin;
  /// 火花の長さと太さを決める基準寸法（論理ピクセル）。
  final double size;

  const _Spark({
    required this.x0,
    required this.y0,
    required this.vx,
    required this.vy,
    required this.spin,
    required this.size,
  });
}

/// 進捗から、画面を横切る光帯と両側から飛ぶ火花の1フレームを描画します。
class _CutInPainter extends CustomPainter {
  /// 開始を0、完了を1とする進捗。
  final double t01;
  /// 光帯と火花に共通する不透明度（0から1）。
  final double opacity;
  /// 光帯の水平移動を決める横断位置（−1から1）。
  final double sweep;
  /// 開始時に決めた火花の初期条件。
  final List<_Spark> sparks;
  /// 正規化した進捗を火花の経過秒数に換算するための時間。
  final Duration duration;

  _CutInPainter({
    required this.t01,
    required this.opacity,
    required this.sweep,
    required this.sparks,
    required this.duration,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0.0) return;

    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.5, h * 0.5);

    
    final angle = -0.30; 

    void band({
      required double dy,
      required double thickness,
      required double xMul,
      required List<Color> colors,
      double alphaMul = 1.0,
    }) {
      final dx = sweep * w * xMul;
      canvas.save();
      canvas.translate(center.dx + dx, center.dy + dy);
      canvas.rotate(angle);
      final rect = Rect.fromCenter(
        center: Offset.zero,
        width: w * 1.35,
        height: thickness,
      );
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(999));

      
      
      // 2色なら停止位置を省略し、それ以外は色数と同数の位置を等間隔に割り当てます。
      final shaderColors = colors
          .map(
            (c) => c.withValues(
              alpha: (opacity * alphaMul).clamp(0.0, 1.0),
            ),
          )
          .toList();

      final List<double>? stops = (shaderColors.length == 2)
          ? null
          : List<double>.generate(
              shaderColors.length,
              (i) => shaderColors.length <= 1
                  ? 0.0
                  : i / (shaderColors.length - 1),
            );

      final paint = Paint()
        ..shader = ui.Gradient.linear(
          rect.topLeft,
          rect.topRight,
          shaderColors,
          stops,
        );
      canvas.drawRRect(rrect, paint);
      canvas.restore();
    }

    band(
      dy: -h * 0.10,
      thickness: h * 0.16,
      xMul: 0.95,
      colors: const [
        Color(0x00000000),
        Color(0xFF7EE4FF),
        Color(0xFFFFFFFF),
        Color(0xFFFF8DB8),
        Color(0x00000000),
      ],
      alphaMul: 0.55,
    );

    band(
      dy: h * 0.02,
      thickness: h * 0.10,
      xMul: 1.08,
      colors: const [
        Color(0x00000000),
        Color(0xFF60A5FA),
        Color(0xFFE2E8F0),
        Color(0xFFFB7185),
        Color(0x00000000),
      ],
      alphaMul: 0.42,
    );

    band(
      dy: h * 0.12,
      thickness: h * 0.04,
      xMul: 1.20,
      colors: const [
        Color(0x00000000),
        Color(0xFFFFFFFF),
        Color(0x00000000),
      ],
      alphaMul: 0.30,
    );

    
    if (sparks.isNotEmpty) {
      final seconds = (duration.inMilliseconds / 1000.0) * t01;
      final paint = Paint()..style = PaintingStyle.fill;

      for (final s in sparks) {
        final xNorm = s.x0 + s.vx * seconds * 0.45;
        final yNorm = s.y0 + s.vy * seconds * 0.45;
        if (xNorm < -1.4 || xNorm > 1.4 || yNorm < -1.2 || yNorm > 1.2) continue;
        final pos = Offset(center.dx + xNorm * w, center.dy + yNorm * h);

        final localFade = (1.0 - (t01 - 0.65).clamp(0.0, 0.35) / 0.35);
        paint.color = const Color(0xFFE2E8F0)
            .withValues(alpha: (opacity * 0.85 * localFade).clamp(0.0, 1.0));

        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.rotate(s.spin * seconds);

        final len = s.size * 3.2;
        final thick = s.size * 0.55;
        final rect = Rect.fromCenter(
          center: Offset.zero,
          width: len,
          height: thick,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(999)),
          paint,
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CutInPainter oldDelegate) {
    return oldDelegate.t01 != t01 ||
        oldDelegate.opacity != opacity ||
        oldDelegate.sweep != sweep ||
        oldDelegate.sparks != sparks;
  }
}

/// 作った画像フィルターを、その場で背景ウィジェットに渡すためのファイル内拡張。
extension _Let<T> on T {
  /// この値を [f] に渡し、その結果を式の続きとして返します。
  R let<R>(R Function(T it) f) => f(this);
}
