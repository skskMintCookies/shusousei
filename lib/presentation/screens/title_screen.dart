// 起動直後のタイトルとメニューを表示し、合言葉入力・端末の事前確認・設定・ヘルプへの入口を提供します。


import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/glass_panel.dart';
import '../widgets/help_menu_modal.dart';
import '../widgets/settings_modal.dart';
import '../widgets/table_background.dart';
import 'online_home_screen.dart';
import 'online_preflight_screen.dart';


/// タップまたはキー入力で開始案内からメニューに切り替わる、アプリの初期画面です。
class ModernTitleScreen extends StatefulWidget {
  
  /// 開始案内が表示された状態からタイトルを開きます。
  const ModernTitleScreen({super.key});

  @override
  State<ModernTitleScreen> createState() => _ModernTitleScreenState();
}

/// 最初の入力を待ち、タイトル・案内・背景それぞれのアニメーションを画面の生存期間に合わせて管理します。
class _ModernTitleScreenState extends State<ModernTitleScreen>
    with TickerProviderStateMixin {
  
  /// 画面生成と同時に一度進行し、ロゴの移動・フェードとメニューのフェードを駆動します。
  late final AnimationController _introCtrl;

  
  /// 開始案内の不透明度を往復させるアニメーションです。
  late final AnimationController _pulseCtrl;

  
  /// 背景粒子の描画に渡す、繰り返し再生される時間軸です。
  late final AnimationController _bgCtrl;

  
  
  
  /// 開始入力を受けており、開始案内の代わりにメニューを表示するかどうかを示します。
  bool _started = false;

  
  
  /// 画面上の開始操作をキーボードでも受け取るためのフォーカスです。
  final FocusNode _focusNode = FocusNode(debugLabel: 'title_screen_focus');

  /// 三つのアニメーションを開始し、最初のフレームの後にキーボード入力のフォーカスを要求します。
  @override
  void initState() {
    super.initState();
    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _bgCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusNode.requestFocus();
    });
  }

  /// 画面が破棄されるときに各アニメーションと入力フォーカスを解放します。
  @override
  void dispose() {
    _introCtrl.dispose();
    _pulseCtrl.dispose();
    _bgCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  
  /// 最初のタップまたはキー押下で、同じ画面内のメニューに切り替えます。
  void _enterMenu() {
    if (_started) return;
    setState(() => _started = true);
  }

  
  /// タイトルを残したまま、表示名・合言葉・役割の入力画面を開きます。
  void _goOnline() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const OnlineHomeScreen()));
  }

  /// 対戦に参加する前に確認できる、端末設定と権限の画面を開きます。
  void _openPreflight() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const OnlinePreflightScreen()));
  }

  
  /// 対戦中の降参操作を含まない設定シートを開きます。
  Future<void> _openSettings() async {
    await showSettingsModal(context);
  }

  /// ヘルプ項目を選ぶシートを開き、文書が選ばれた場合はそのダイアログが閉じるまで待ちます。
  Future<void> _openHelpMenu() async {
    await showHelpMenuModal(context);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = MediaQuery.of(context).size;
    // 画面幅に応じてロゴと開始案内の文字・アイコンの大きさを切り替えます。
    final isCompact = size.width < 720;

    
    final logoFade = CurvedAnimation(
      parent: _introCtrl,
      curve: Curves.easeOutCubic,
    );
    final logoSlide = Tween<double>(
      begin: 14,
      end: 0,
    ).animate(CurvedAnimation(parent: _introCtrl, curve: Curves.easeOutCubic));

    
    // 画面を開いた時点から進む導入演出の後半を使うので、メニュー表示時にフェードを最初から再生しません。
    final menuFade = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.15, 1.0, curve: Curves.easeOut),
    );

    return Scaffold(
      body: KeyboardListener(
        focusNode: _focusNode,
        
        
        onKeyEvent: (event) {
          if (event is! KeyDownEvent) return;
          
          _enterMenu();
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _enterMenu,
          child: Stack(
            children: [
              
              const Positioned.fill(child: TableBackground(seed: 42)),

              
              Positioned.fill(
                child: IgnorePointer(child: _TitleFxLayer(controller: _bgCtrl)),
              ),

              
              if (_started)
                SafeArea(
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10, right: 10),
                      child: _TopIconRow(
                        onHelp: _openHelpMenu,
                        onSettings: _openSettings,
                        iconColor: scheme.onSurface.withValues(alpha: 0.86),
                      ),
                    ),
                  ),
                ),

              
              SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 860),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          
                          AnimatedBuilder(
                            animation: logoFade,
                            builder: (_, _) {
                              return Opacity(
                                opacity: logoFade.value,
                                child: Transform.translate(
                                  offset: Offset(0, logoSlide.value),
                                  child: _GameLogo(
                                    compact: isCompact,
                                    titleColor: scheme.onSurface,
                                    accent: scheme.primary,
                                  ),
                                ),
                              );
                            },
                          ),

                          
                          if (!_started)
                            _TapToStart(
                              pulse: _pulseCtrl,
                              color: scheme.onSurface.withValues(alpha: 0.90),
                              compact: isCompact,
                            )
                          else
                            FadeTransition(
                              opacity: menuFade,
                              child: _MainMenu(
                                compact: isCompact,
                                onOnline: _goOnline,
                                onPreflight: _openPreflight,
                                onSettings: _openSettings,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


/// 開始後にタイトル右上へ表示する、ヘルプと設定へのショートカットです。
class _TopIconRow extends StatelessWidget {
  final VoidCallback onHelp;
  final VoidCallback onSettings;
  final Color iconColor;

  const _TopIconRow({
    required this.onHelp,
    required this.onSettings,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _IconPillButton(
          tooltip: 'ヘルプ',
          icon: Icons.help_outline_rounded,
          onPressed: onHelp,
          iconColor: iconColor,
        ),
        _IconPillButton(
          tooltip: '設定',
          icon: Icons.settings_rounded,
          onPressed: onSettings,
          iconColor: iconColor,
        ),
      ],
    );
  }
}


/// ポインターが重なったときだけ拡大する、タイトル右上のアイコンボタンです。
class _IconPillButton extends StatefulWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final Color iconColor;

  const _IconPillButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    required this.iconColor,
  });

  @override
  State<_IconPillButton> createState() => _IconPillButtonState();
}

/// ポインターの出入りを監視してボタンの拡大表示を切り替えます。
class _IconPillButtonState extends State<_IconPillButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedScale(
        scale: _hover ? 1.04 : 1.0,
        duration: const Duration(milliseconds: 120),
        child: GlassPanel(
          padding: EdgeInsets.zero,
          child: IconButton(
            tooltip: widget.tooltip,
            onPressed: widget.onPressed,
            icon: Icon(widget.icon, color: widget.iconColor),
          ),
        ),
      ),
    );
  }
}


/// 和文・欧文のタイトルを組み合わせ、画面幅の区分に合わせて見出しの文字サイズを選びます。
class _GameLogo extends StatelessWidget {
  final bool compact;
  final Color titleColor;
  final Color accent;

  const _GameLogo({
    required this.compact,
    required this.titleColor,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final titleStyle =
        (compact ? text.displaySmall : text.displayMedium)?.copyWith(
          fontWeight: FontWeight.w900,
          letterSpacing: compact ? 0.8 : 1.2,
          height: 1.0,
          shadows: [
            Shadow(
              blurRadius: 22,
              color: accent.withValues(alpha: 0.24),
              offset: const Offset(0, 8),
            ),
            Shadow(
              blurRadius: 10,
              color: Colors.black.withValues(alpha: 0.55),
              offset: const Offset(0, 6),
            ),
          ],
        ) ??
        const TextStyle(fontSize: 54, fontWeight: FontWeight.w900);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ShaderMask(
          shaderCallback: (rect) {
            return LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                titleColor,
                titleColor.withValues(alpha: 0.90),
                accent.withValues(alpha: 0.95),
              ],
              stops: const [0.0, 0.55, 1.0],
            ).createShader(rect);
          },
          blendMode: BlendMode.srcIn,
          child: Text('酒相性', textAlign: TextAlign.center, style: titleStyle),
        ),

        Text(
          'SHUSOUSEI',
          textAlign: TextAlign.center,
          style: text.titleMedium?.copyWith(
            letterSpacing: 3.0,
            color: titleColor.withValues(alpha: 0.78),
          ),
        ),
      ],
    );
  }
}


/// 画面幅と Web かどうかに合わせた開始案内を、受け取ったアニメーションで明滅させます。
class _TapToStart extends StatelessWidget {
  /// タイトル画面が生成・破棄する往復アニメーションです。
  final AnimationController pulse;
  final Color color;
  final bool compact;

  const _TapToStart({
    required this.pulse,
    required this.color,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AnimatedBuilder(
      animation: pulse,
      builder: (_, _) {
        final t = pulse.value;
        final opacity = 0.35 + (0.55 * t);
        return Opacity(
          opacity: opacity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                kIsWeb ? 'クリック / いずれかのキーで開始' : 'タップして開始',
                textAlign: TextAlign.center,
                style: (compact ? text.titleMedium : text.titleLarge)?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),

              Icon(
                Icons.keyboard_double_arrow_down_rounded,
                color: color,
                size: compact ? 26 : 30,
              ),
            ],
          ),
        );
      },
    );
  }
}


/// 合言葉入力と端末の事前確認を開くメニューです。
///
/// 設定は右上のボタンから開きます。
class _MainMenu extends StatelessWidget {
  /// 呼び出し元から渡される画面幅の区分です。
  ///
  /// 現在のメニューボタンの配置には使いません。
  final bool compact;
  final VoidCallback onOnline;
  final VoidCallback onPreflight;
  /// 呼び出し元の設定操作です。
  ///
  /// 現在のメニュー内には接続先のボタンがありません。
  final VoidCallback onSettings;

  const _MainMenu({
    required this.compact,
    required this.onOnline,
    required this.onPreflight,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: onOnline,
            icon: const Icon(Icons.wifi_tethering_rounded),
            label: const Text('はじめる'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onPreflight,
            icon: const Icon(Icons.verified_user_rounded),
            label: const Text('対戦準備(権限確認)'),
          ),
        ],
      ),
    );
  }
}


/// タップを受ける UI から独立して、タイトル背景の光の粒を描画するレイヤーです。
class _TitleFxLayer extends StatelessWidget {
  final Animation<double> controller;

  const _TitleFxLayer({required this.controller});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _TitleFxPainter(
        t: controller,
        seed: 2025,
        accent: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}

/// 一定の乱数シードで粒子を配置し、アニメーションの進行に合わせて位置を描き直す描画処理です。
class _TitleFxPainter extends CustomPainter {
  
  /// 背景の一周期を 0 から 1 で表す値です。
  ///
  /// 更新に合わせて再描画します。
  final Animation<double> t;
  /// 粒子の初期位置・大きさ・動き・透明度を同じ組み合わせで再生成するための値です。
  final int seed;
  final Color accent;

  /// この描画オブジェクトの生成時に一度決まる粒子の初期条件です。
  late final List<_FxParticle> _particles;
  late final math.Random _rnd;

  /// [seed] から粒子配置を決め、[t] を再描画通知の受信元にします。
  _TitleFxPainter({required this.t, required this.seed, required this.accent})
    : super(repaint: t) {
    _rnd = math.Random(seed);
    _particles = List.generate(22, (i) {
      final x = _rnd.nextDouble();
      final y = _rnd.nextDouble();
      final r = 0.006 + _rnd.nextDouble() * 0.020;
      final s = 0.02 + _rnd.nextDouble() * 0.06;
      final drift = 0.6 + _rnd.nextDouble() * 1.6;
      final phase = _rnd.nextDouble() * math.pi * 2;
      final alpha = 0.04 + _rnd.nextDouble() * 0.06;
      return _FxParticle(
        x: x,
        y: y,
        radius: r,
        speed: s,
        drift: drift,
        phase: phase,
        alpha: alpha,
      );
    });
  }

  /// 正規化した粒子位置を描画領域の座標に、半径を短辺基準の長さに変換し、最後に背景へ光を重ねます。
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final time = t.value;
    final minSide = math.min(size.width, size.height);

    
    for (final p in _particles) {
      
      // 位置は描画面に対する割合に折り返し、横方向の揺れには粒子ごとの位相を使います。
      final y = (p.y + time * p.speed) % 1.0;
      final x =
          (p.x + math.sin(time * p.drift * math.pi * 2 + p.phase) * 0.015) %
          1.0;
      final center = Offset(x * size.width, y * size.height);
      final radius = p.radius * minSide;

      final c1 = accent.withValues(alpha: p.alpha);
      final c2 = Colors.transparent;
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [c1, c2],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    
    final haze = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.0, -0.05),
        radius: 1.10,
        colors: [Colors.white.withValues(alpha: 0.020), Colors.transparent],
        stops: const [0.0, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, haze);
  }

  /// 描画オブジェクトの差し替え時はシードまたは色の変更を調べます。
  ///
  /// 時間経過の再描画は [t] の通知で行います。
  @override
  bool shouldRepaint(covariant _TitleFxPainter oldDelegate) {
    
    return oldDelegate.seed != seed || oldDelegate.accent != accent;
  }
}

/// 背景粒子一個の初期位置と、一周期における移動・描画の係数です。
class _FxParticle {
  /// 描画幅に対する初期の横位置（0 以上 1 未満）です。
  final double x;
  /// 描画高さに対する初期の縦位置（0 以上 1 未満）です。
  final double y;
  /// 描画領域の短辺に対する半径の割合です。
  final double radius;
  /// アニメーション一周期に縦方向へ移動する、画面高さに対する割合です。
  final double speed;
  /// 横揺れの正弦波がアニメーション一周期の間に進む周期数です。
  final double drift;
  /// 横揺れの初期位相（ラジアン）です。
  final double phase;
  /// 粒子中心に描画する色の不透明度です。
  final double alpha;

  const _FxParticle({
    required this.x,
    required this.y,
    required this.radius,
    required this.speed,
    required this.drift,
    required this.phase,
    required this.alpha,
  });
}
