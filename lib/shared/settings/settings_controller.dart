// アプリの BGM 音量をメモリで管理し、設定画面と音声プレイヤーに変更を通知します。


import 'package:flutter/foundation.dart';


/// 起動時に一つ生成し、設定画面と BGM 管理が共有する音量の状態です。
class SettingsController extends ChangeNotifier {
  
  /// 現在の音量です。生成時は 0.5 で、永続ストレージからの読み込みは行いません。
  double _bgmVolume = 0.5;

  
  /// 無音を 0.0、最大を 1.0 とする BGM 音量です。
  double get bgmVolume => _bgmVolume;

  
  /// [v] を 0.0～1.0 に収め、適用値が前回と異なる場合にだけ購読者に通知します。
  void setBgmVolume(double v) {
    
    final nv = v.clamp(0.0, 1.0);

    
    if (nv == _bgmVolume) return;

    
    _bgmVolume = nv;

    
    notifyListeners();
  }
}
