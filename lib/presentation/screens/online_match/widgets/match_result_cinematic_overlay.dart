// 対戦画面の最前面付近に重ねる試合結果演出。勝者の席を表示結果に変換し、演出中の操作制御を親に通知します。


import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/material.dart';
import '../online_match_animation_constants.dart';
import 'package:flutter/services.dart';

/// 自分の席を基準にした結果演出の種類。
///
/// 試合自体の勝敗判定には使いません。
enum MatchResultKind { victory, defeat, draw }

/// 試合終了への遷移をきっかけに、結果に応じた文字・粒子・触覚フィードバックを再生します。
///
/// [finished] が偽から真へ変化すると開始を予約します。
/// 初回構築時から真の場合は開始を予約しません。表示中は背後の盤面へのポインター入力を遮ります。
class MatchResultCinematicOverlay extends StatefulWidget {
  /// サーバーが試合終了を示し、親画面でも終了表示が許可されたかどうか。
  final bool finished;
  /// 勝者の席。
  ///
  /// `null` は引き分け、[mySeat] と一致すれば勝利、それ以外は敗北です。
  final dynamic winner;
  /// 結果を勝利・敗北に読み替える基準となる自分の席。
  final String mySeat;
  /// コントローラーの初期再生時間と、進捗から粒子の経過秒数を換算する時間。
  final Duration duration;

  
  
  /// 演出の開始・完了・中断時に、実際の表示状態をフレーム後に伝える通知先。
  final ValueChanged<bool>? onActiveChanged;

  /// 結果演出に必要な終了状態と自分の席を受け取ります。
  const MatchResultCinematicOverlay({
    super.key,
    required this.finished,
    required this.winner,
    required this.mySeat,
    this.duration = kOnlineMatchMatchResultCinematicDuration,
    this.onActiveChanged,
  });

  @override
  State<MatchResultCinematicOverlay> createState() =>
      _MatchResultCinematicOverlayState();
}

/// 表示状態と再生開始の世代を管理し、同じ演出の間は生成済みの粒子を使い回します。
class _MatchResultCinematicOverlayState extends State<MatchResultCinematicOverlay>
    with SingleTickerProviderStateMixin {
  /// 1回の結果演出の進捗を0から1まで進めるコントローラー。
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  /// 結果演出が表示中かどうか。
  ///
  /// 開始前の待機中と完了後は偽です。
  bool _active = false;

  /// 遅延開始を識別する世代番号。
  ///
  /// 途中で終了状態が切り替わると古い予約は無効です。
  int _startToken = 0;

  /// [active] の変更をフレームの後で親へ通知し、その時点で破棄済みなら通知しません。
  void _notifyActiveChanged(bool active) {
    final cb = widget.onActiveChanged;
    if (cb == null) return;

    
    
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      cb(active);
    });
  }

  
  /// 今回の結果演出に使う粒子の初期条件。
  ///
  /// 毎フレームは再生成しません。
  final List<_Particle> _particles = <_Particle>[];

  /// 受信した [winner] を、端末の席から見た結果種別に変換します。
  MatchResultKind _kindFrom(dynamic winner) {
    if (winner == null) return MatchResultKind.draw;
    if (winner == widget.mySeat) return MatchResultKind.victory;
    return MatchResultKind.defeat;
  }

  /// 再生完了でオーバーレイを取り除き、親に操作を戻すための通知を登録します。
  @override
  void initState() {
    super.initState();
    _c.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (!_active) return;
        setState(() => _active = false);
        _notifyActiveChanged(false);
      }
    });
  }

  /// 終了への遷移で遅延開始を予約し、終了状態が解除されたら予約と再生中の表示を無効にします。
  @override
  void didUpdateWidget(covariant MatchResultCinematicOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);

    final becameFinished = !oldWidget.finished && widget.finished;
    final becameUnfinished = oldWidget.finished && !widget.finished;

    if (becameUnfinished) {
      
      _startToken += 1;
      _c.reset();
      _particles.clear();
      if (_active) {
        setState(() => _active = false);
        _notifyActiveChanged(false);
      }
      return;
    }

    if (becameFinished) {
      _startToken += 1;
      final token = _startToken;

      
      Future.delayed(kOnlineMatchMatchResultStartDelay, () {
        if (!mounted) return;
        if (!widget.finished) return;
        if (token != _startToken) return;
        _start();
      });
    }
  }

  /// 勝敗に応じて触覚フィードバックを要求し、粒子を作り直して先頭から演出を再生します。
  void _start() {
    final kind = _kindFrom(widget.winner);

    
    if (kind == MatchResultKind.victory) {
      HapticFeedback.heavyImpact();
    } else if (kind == MatchResultKind.defeat) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }

    _particles
      ..clear()
      ..addAll(_spawnParticles(kind, count: kind == MatchResultKind.victory ? kOnlineMatchMatchResultParticlesVictoryCount : kOnlineMatchMatchResultParticlesNonVictoryCount));

    setState(() => _active = true);
    _notifyActiveChanged(true);
    _c.forward(from: 0);
  }

  /// [kind] に応じた位置・速度・形・色を持つ [count] 個の粒子を、再生開始時に生成します。
  List<_Particle> _spawnParticles(MatchResultKind kind, {required int count}) {
    
    final seed = DateTime.now().microsecondsSinceEpoch & 0x7fffffff;
    final rnd = math.Random(seed);

    final list = <_Particle>[];
    for (var i = 0; i < count; i++) {
      
      final isConfetti = kind == MatchResultKind.victory;

      final x0 = isConfetti ? rnd.nextDouble() : (rnd.nextDouble() * 0.22 - 0.11);
      final y0 = isConfetti ? (-0.9 - rnd.nextDouble() * 0.25) : (-0.05 + rnd.nextDouble() * 0.1);

      final vx = isConfetti
          ? (rnd.nextDouble() * 0.9 - 0.45)
          : (rnd.nextDouble() * 1.6 - 0.8);
      final vy = isConfetti
          ? (0.55 + rnd.nextDouble() * 1.0)
          : (-0.2 + rnd.nextDouble() * 0.9);

      final spin = (rnd.nextDouble() * 10 - 5);
      final size = isConfetti ? (2.4 + rnd.nextDouble() * 4.2) : (2.0 + rnd.nextDouble() * 3.6);

      
      final color = switch (kind) {
        MatchResultKind.victory => _pick(rnd, const [
            Color(0xFFFFE08A),
            Color(0xFFFFC04D),
            Color(0xFFB7FFCE),
            Color(0xFF7EE4FF),
            Color(0xFFFF8DB8),
          ]),
        MatchResultKind.defeat => _pick(rnd, const [
            Color(0xFF96B7FF),
            Color(0xFFB69CFF),
            Color(0xFF6DE2FF),
            Color(0xFF7A8BFF),
            Color(0xFFB2C0FF),
          ]),
        MatchResultKind.draw => _pick(rnd, const [
            Color(0xFFFFFFFF),
            Color(0xFFCBD5E1),
            Color(0xFFE2E8F0),
          ]),
      };

      list.add(
        _Particle(
          x0: x0,
          y0: y0,
          vx: vx,
          vy: vy,
          spin: spin,
          size: size,
          color: color,
          shape: isConfetti ? _ParticleShape.confettiRect : _ParticleShape.shard,
        ),
      );
    }
    return list;
  }

  /// 空でない候補列 [xs] から、与えられた乱数生成器 [rnd] で色などの値を1つ選びます。
  static T _pick<T>(math.Random rnd, List<T> xs) => xs[rnd.nextInt(xs.length)];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_active) return const SizedBox.shrink();

    final kind = _kindFrom(widget.winner);
    final label = switch (kind) {
      MatchResultKind.victory => 'VICTORY',
      MatchResultKind.defeat => 'DEFEAT',
      MatchResultKind.draw => 'DRAW',
    };

    return Positioned.fill(
      child: AbsorbPointer(
        absorbing: true,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value.clamp(0.0, 1.0);
            final ease = Curves.easeOutCubic.transform(t);

            
            // 終盤は背景・ロゴ・粒子を薄くし、勝利時だけ序盤に閃光、敗北時だけ減衰する横揺れを加えます。
            final fadeOut = t < 0.82
                ? 1.0
                : (1.0 - ((t - 0.82) / 0.18)).clamp(0.0, 1.0);

            
            final flash = (kind == MatchResultKind.victory)
                ? (math.sin(math.pi * (t.clamp(0.0, 0.28) / 0.28))
                        .clamp(0.0, 1.0) *
                    0.28)
                : 0.0;

            final shake = (kind == MatchResultKind.defeat)
                ? (math.sin(2 * math.pi * 10 * t) *
                    (1.0 - t) *
                    8.0)
                : 0.0;

            final scale = 0.90 + 0.18 * ease;

            final vignette = _resultVignette(kind)
                .withValues(alpha: 0.62 * fadeOut);

            return Transform.translate(
              offset: Offset(shake, 0),
              child: Stack(
                children: [
                  
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(0, -0.1),
                          radius: 1.2,
                          colors: [
                            vignette,
                            Colors.black.withValues(alpha: 0.82 * fadeOut),
                          ],
                        ),
                      ),
                    ),
                  ),

                  
                  if (flash > 0)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: flash,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.white.withValues(alpha: 0.85),
                                  Colors.white.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                  
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _ResultParticlePainter(
                        kind: kind,
                        particles: _particles,
                        t01: t,
                        duration: widget.duration,
                        globalOpacity: fadeOut,
                      ),
                    ),
                  ),

                  
                  Center(
                    child: Opacity(
                      opacity: fadeOut,
                      child: Transform.scale(
                        scale: scale,
                        child: _ResultLogo(kind: kind, label: label),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// 結果によって切り替える背景グラデーションの中心色。
  Color _resultVignette(MatchResultKind kind) {
    return switch (kind) {
      
      MatchResultKind.victory => const Color(0xFF7A4E00),
      
      MatchResultKind.defeat => const Color(0xFF1A1B4C),
      MatchResultKind.draw => const Color(0xFF1F2937),
    };
  }
}

/// 結果名を、勝利・敗北・引き分けに応じた光彩付きの文字で表示します。
class _ResultLogo extends StatelessWidget {
  /// ロゴの光彩色に使う自分視点の結果。
  final MatchResultKind kind;
  /// 中央に描く結果名。
  final String label;
  const _ResultLogo({required this.kind, required this.label});

  @override
  Widget build(BuildContext context) {
    final glow = switch (kind) {
      MatchResultKind.victory => const Color(0xFFFFD36A),
      MatchResultKind.defeat => const Color(0xFF9DB0FF),
      MatchResultKind.draw => Colors.white,
    };

    final base = Theme.of(context).colorScheme.onSurface;

    return Text(
      label,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 56,
        fontWeight: FontWeight.w900,
        letterSpacing: 2.2,
        color: base,
        shadows: [
          Shadow(
            blurRadius: 26,
            offset: const Offset(0, 10),
            color: Colors.black.withValues(alpha: 0.58),
          ),
          Shadow(
            blurRadius: 18,
            offset: const Offset(0, 0),
            color: glow.withValues(alpha: 0.55),
          ),
        ],
      ),
    );
  }
}

/// 粒子を勝利用の角丸の紙吹雪と、それ以外の三角形の破片に描き分ける種別。
enum _ParticleShape { confettiRect, shard }

/// 再生開始時に決定する1粒の初期条件。
///
/// 座標は描画領域の中心を基準とする相対値です。
class _Particle {
  /// 初期X座標。
  ///
  /// 中心からの距離を描画幅に対する比で表します。
  final double x0;
  /// 初期Y座標。
  ///
  /// 中心からの距離を描画高さに対する比で表します。
  final double y0;
  /// 経過秒数と描画時の係数を掛けてX変位を求める速度パラメーター。
  final double vx;
  /// 経過秒数と描画時の係数を掛けてY変位を求める初速度パラメーター。
  final double vy;
  /// 回転速度（ラジアン毎秒）。
  final double spin;
  /// 図形の幅・高さを決める基準寸法（論理ピクセル）。
  final double size;
  /// フェードを適用する前の粒子色。
  final Color color;
  /// 描画する紙吹雪または破片の形状。
  final _ParticleShape shape;

  const _Particle({
    required this.x0,
    required this.y0,
    required this.vx,
    required this.vy,
    required this.spin,
    required this.size,
    required this.color,
    required this.shape,
  });
}

/// 固定された粒子の初期条件と現在の進捗から、1フレーム分の位置・回転・透明度を算出します。
class _ResultParticlePainter extends CustomPainter {
  /// 粒子の落下に使う加速度の選択基準。
  final MatchResultKind kind;
  /// 再生開始時に決定した粒子群。
  ///
  /// 空なら描画しません。
  final List<_Particle> particles;
  /// 開始を0、完了を1とする現在の進捗。
  final double t01;
  /// [t01] を経過秒数に換算する演出時間。
  final Duration duration;
  /// 終盤のフェードを含む全体の不透明度（0から1）。
  final double globalOpacity;

  _ResultParticlePainter({
    required this.kind,
    required this.particles,
    required this.t01,
    required this.duration,
    required this.globalOpacity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (particles.isEmpty) return;

    final seconds = (duration.inMilliseconds / 1000.0) * t01;
    final g = kind == MatchResultKind.victory ? 1.1 : 1.55; 

    final center = Offset(size.width * 0.5, size.height * 0.5);
    final paint = Paint()..style = PaintingStyle.fill;

    // 正規化した位置を経過秒数から求め、描画対象の範囲に入る粒子だけを画面座標に変換します。
    for (final p in particles) {
      
      final xNorm = p.x0 + p.vx * seconds * 0.28;
      final yNorm = p.y0 + p.vy * seconds * 0.42 + 0.5 * g * seconds * seconds * 0.18;

      
      if (yNorm > 1.2 || yNorm < -1.5 || xNorm < -1.2 || xNorm > 1.2) continue;

      final pos = Offset(
        center.dx + xNorm * size.width,
        center.dy + yNorm * size.height,
      );

      final localFade = (1.0 - (t01 - 0.75).clamp(0.0, 0.25) / 0.25);
      paint.color = p.color.withValues(alpha: (0.95 * localFade * globalOpacity).clamp(0.0, 1.0));

      final rot = p.spin * seconds;
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(rot);

      switch (p.shape) {
        case _ParticleShape.confettiRect:
          final w = p.size * 1.35;
          final h = p.size * 0.55;
          final r = RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: w, height: h),
            const Radius.circular(1.2),
          );
          canvas.drawRRect(r, paint);
          break;

        case _ParticleShape.shard:
          
          final s = p.size;
          final path = Path()
            ..moveTo(-s, -s * 0.4)
            ..lineTo(s, 0)
            ..lineTo(-s * 0.2, s)
            ..close();
          canvas.drawPath(path, paint);
          break;
      }

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ResultParticlePainter oldDelegate) {
    return oldDelegate.t01 != t01 ||
        oldDelegate.globalOpacity != globalOpacity ||
        oldDelegate.particles != particles ||
        oldDelegate.kind != kind;
  }
}