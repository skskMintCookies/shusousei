// アプリの起動点です。端末の表示設定を要求してから、音量設定と BGM を共有するタイトル画面を開きます。
// 対戦の画面経路は、タイトル → 名前・合言葉の入力 → Nearby の接続確認 → ロビー → 対戦です。
// ロビーと対戦画面は同じ通信ポートを引き継ぎます。ホスト端末のセッション管理が両席の要求を受け、
// ゲームエンジンで決定した結果を配信し、各端末の対戦コントローラーがその結果を盤面の演出に反映します。


import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'shared/audio/bgm_manager.dart';
import 'shared/settings/settings_controller.dart';
import 'shared/settings/settings_scope.dart';
import 'presentation/screens/title_screen.dart';
import 'presentation/theme/app_theme.dart';


/// Flutter のバインディングを初期化し、端末の画面設定を待ってからアプリを起動します。
///
/// 設定と BGM 管理をここで結び付け、再生の初期化はルートの State に委ねます。
Future<void> main() async {

  
  WidgetsFlutterBinding.ensureInitialized();

  
  await _applyPortraitOnly();

  
  
  await _applyImmersiveSticky();

  
  final settings = SettingsController();

  
  final bgm = BgmManager.initSingleton(settings);

  
  runApp(ShusouseiApp(settings: settings, bgm: bgm));
}


/// 端末に正立の縦向きを要求し、プラットフォームへの呼び出し完了を返します。
Future<void> _applyPortraitOnly() async {
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ]);
}


/// システム UI の表示モードに [SystemUiMode.immersiveSticky] を要求します。
Future<void> _applyImmersiveSticky() async {
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
}


/// 画面全体で音量設定を共有し、タイトル画面を初期ルートとするアプリです。
class ShusouseiApp extends StatefulWidget {

  
  /// 設定画面と再生側が参照する同一の音量設定です。
  final SettingsController settings;

  
  /// ユーザー操作とルート破棄の通知先となる BGM 管理インスタンスです。
  final BgmManager bgm;

  
  /// 起動時に用意した [settings] と [bgm] をルートに引き継ぎます。
  const ShusouseiApp({super.key, required this.settings, required this.bgm});

  
  @override
  State<ShusouseiApp> createState() => _ShusouseiAppState();
}


/// アプリの復帰時に表示設定を再適用し、ポインター操作を音声再生の再試行に渡します。
class _ShusouseiAppState extends State<ShusouseiApp> with WidgetsBindingObserver {

  
  /// 復帰通知を購読し、初回描画後の表示モード再適用と BGM 初期化を開始します。
  @override
  void initState() {
    super.initState();

    
    WidgetsBinding.instance.addObserver(this);

    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyImmersiveSticky();
    });

    
    widget.bgm.init();
  }

  /// 復帰通知から 100 ミリ秒後に、縦向き、システム UI の順で再要求します。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    
    if (state == AppLifecycleState.resumed) {
      
      Future<void>.delayed(const Duration(milliseconds: 100), () async {
        await _applyPortraitOnly();
        await _applyImmersiveSticky();
      });
    }
  }

  
  /// 復帰通知を解除し、BGM の非同期終了処理を開始します。
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.bgm.dispose();
    super.dispose();
  }

  
  /// 初期ルートと以後の画面を [SettingsScope] およびポインター入力の監視対象にします。
  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        widget.bgm.onUserGesture();
      },
      child: SettingsScope(
        controller: widget.settings,
        child: MaterialApp(
          title: '酒相性（SHUSOUSEI）',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          
          home: const ModernTitleScreen(),
        ),
      ),
    );
  }
}
