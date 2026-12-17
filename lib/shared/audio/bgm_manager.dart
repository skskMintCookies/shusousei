// アプリ内で一つの音声プレイヤーを共有し、タイトル・対戦の曲切り替え、音量変更、アプリの休止・復帰を扱います。


import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';

import '../settings/settings_controller.dart';


/// 設定とアプリのライフサイクルに連動して BGM をループ再生する管理オブジェクトです。
///
/// ルートが初期化と破棄を担当し、対戦画面が曲を切り替えます。自動再生を拒否されたと判断した場合、指定済みの曲が再生中でなければポインターの押下時に再試行します。
class BgmManager with WidgetsBindingObserver {
  
  /// [initSingleton] が最初に登録したインスタンスです。[dispose] では参照を消去しません。
  static BgmManager? _instance;

  
  /// 起動時に登録した共有インスタンスです。[initSingleton] より先には参照できません。
  static BgmManager get instance {
    
    final inst = _instance;

    assert(inst != null, 'BgmManager が初期化されていません。main.dart で init してください。');
    return inst!;
  }

  
  /// 初回だけ [settings] に結び付いたインスタンスを登録し、以後は登録済みのものを返します。
  static BgmManager initSingleton(SettingsController settings) {
    _instance ??= BgmManager._(settings);
    return _instance!;
  }

  
  BgmManager._(this._settings);

  
  /// 音量変更を購読する設定です。
  final SettingsController _settings;

  
  /// タイトルと対戦の曲を切り替えて使う単一のプレイヤーです。
  final AudioPlayer _player = AudioPlayer();

  
  /// 最後に指定したアセットです。未指定なら `null` で、読み込みや再生の成功を表す値ではありません。
  String? _currentAsset;

  
  /// 初期化を開始したかどうかを示します。最初の非同期処理を待つ前に有効になります。
  bool _initialized = false;

  
  /// バックグラウンド移行時に記録した、復帰時に再生を試みるかどうかのフラグです。
  bool _shouldResumeAfterPause = false;

  /// 同じバックグラウンド期間で復帰の要否を重ねて記録しないための状態です。
  bool _inBackground = false;

  /// 曲の再生が要求されたかどうかを示します。プレイヤーの現在の再生状態とは別です。
  bool _wantsToPlay = false;

  /// 直列化した処理が実行時に参照する、最後に通知されたライフサイクル状態です。
  AppLifecycleState? _lifecycleState;

  /// 休止・再開の非同期操作を直列につなぐ Future です。
  Future<void> _lifecycleSerial = Future<void>.value();

  
  
  /// 再生時の例外が自動再生制限の文言と一致し、操作後の再試行を待っているかどうかを示します。
  bool _autoplayBlocked = false;

  
  /// 最初の呼び出しでライフサイクル監視を登録し、音量を設定して変更を購読した後、タイトル曲の再生を待ちます。
  ///
  /// 初期化中の再呼び出しも、その初期化の完了を待たずに戻ります。
  Future<void> init() async {
    
    if (_initialized) return;

    
    _initialized = true;

    
    WidgetsBinding.instance.addObserver(this);

    
    await _player.setVolume(_settings.bgmVolume);

    
    _settings.addListener(_onSettingsChanged);

    
    await playTitle();
  }

  
  /// 音量の変更値をプレイヤーに渡します。音量反映の完了は待ちません。
  void _onSettingsChanged() {
    
    unawaited(_player.setVolume(_settings.bgmVolume));
  }

  
  /// 起動時または対戦画面を離れたときのタイトル曲をループ再生します。
  Future<void> playTitle() => _playLoop('assets/audio/bgm/title.mp3');

  
  /// 対戦画面が指定する対戦曲をループ再生します。
  Future<void> playBattle() => _playLoop('assets/audio/bgm/battle.mp3');

  
  /// [assetPath] を指定して曲を読み込み、一曲リピートを設定してから再生を要求します。
  ///
  /// 同一アセットが再生中の場合は切り替えません。
  Future<void> _playLoop(String assetPath) async {
    
    if (_currentAsset == assetPath && _player.playing) return;

    
    _currentAsset = assetPath;

    _wantsToPlay = true;

    
    await _player.setAsset(assetPath);

    
    await _player.setLoopMode(LoopMode.one);

    await _safePlay();
  }

  
  /// プレイヤーの再生 Future を待ち、自動再生制限に該当する例外だけを再試行待ちに変えます。
  Future<void> _safePlay() async {
    try {
      
      await _player.play();

      
      _autoplayBlocked = false;

      _wantsToPlay = true;
    } catch (e) {
      
      if (_isAutoplayBlockedError(e)) {
        _autoplayBlocked = true;
        return;
      }

      
      rethrow;
    }
  }

  
  /// [e] の文字列表現に再生拒否とみなす文言が含まれるかを判定します。例外型や OS による判定ではありません。
  bool _isAutoplayBlockedError(Object e) {
    final msg = e.toString();
    
    
    
    return msg.contains('NotAllowedError') ||
        msg.contains("didn't interact with the document") ||
        msg.contains('play() failed');
  }

  
  /// ポインター操作時に必要なら初期化し、自動再生制限で停止している指定済みの曲だけを再試行します。
  Future<void> onUserGesture() async {
    if (!_initialized) {
      await init();
    }

    
    
    
    
    if (_autoplayBlocked && _currentAsset != null && !_player.playing) {
      await _safePlay();
    }
  }

  
  /// 最新のライフサイクル状態に応じ、休止または復帰時の再生を直前の処理の後に実行します。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {

    _lifecycleState = state;

    _lifecycleSerial = _lifecycleSerial.catchError((_) {}).then((_) async {
      // 受信した各状態を順番に再現するのではなく、この処理を実行する時点の最新状態を使います。
      final latest = _lifecycleState;

      if (latest == AppLifecycleState.resumed) {
        _inBackground = false;

        if (_shouldResumeAfterPause && _currentAsset != null) {
          _shouldResumeAfterPause = false;
          await _safePlay();
        }

        return;
      }

      if (latest == AppLifecycleState.inactive ||
          latest == AppLifecycleState.paused ||
          latest == AppLifecycleState.hidden ||
          latest == AppLifecycleState.detached) {

        if (!_inBackground) {
          _inBackground = true;
          _shouldResumeAfterPause = _wantsToPlay || _player.playing;
        }

        await _player.pause();
      }
    }).catchError((_) {});

    unawaited(_lifecycleSerial);
  }

  
  /// 監視と設定購読を解除し、ライフサイクル処理の終了を待ってプレイヤーを破棄します。
  Future<void> dispose() async {
    
    WidgetsBinding.instance.removeObserver(this);

    
    _settings.removeListener(_onSettingsChanged);

    _lifecycleState = AppLifecycleState.detached;
    await _lifecycleSerial.catchError((_) {});

    
    await _player.dispose();
  }
}
