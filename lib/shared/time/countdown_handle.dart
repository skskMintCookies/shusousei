// 対戦画面の期限表示に使う、絶対時刻ベースのカウントダウンです。ターン終了や勝敗はここでは判定しません。


import 'dart:async';
import 'dart:math';


/// 期限と同じ時刻基準の現在時刻を、ミリ秒単位で返すコールバックです。
typedef NowMs = int Function();


/// 残り時間が別の整数秒になったときに、その秒数を受け取るコールバックです。
typedef OnChanged = void Function(int remainingSec);


/// 絶対期限との差を整数秒に変換し、表示値が変化したときだけ通知するタイマーです。
///
/// 周期ごとに残り秒数を減らすのではなく、[nowMs] と最新の期限を読み直します。
class CountdownHandle {
  
  /// 期限を再評価する間隔です。表示する時間の単位はこの間隔とは別に秒です。
  final Duration period;

  
  /// 期限との比較に使う時計です。対戦画面は受信時刻を基に推定したサーバー時刻を渡します。
  final NowMs nowMs;

  /// 周期的な再計算が有効な間だけ保持するタイマーです。
  Timer? _timer;

  
  /// 最後に同期した絶対期限のミリ秒です。`null` は期限なしを表します。
  int? _expiresAtMs;

  
  /// 同じ秒数の再通知を抑える直近の値です。初期値の -1 は未通知を表します。
  int _lastEmitted = -1;

  /// [nowMs] を時刻源とし、既定では 1 秒ごとに再計算します。生成だけでは計時しません。
  CountdownHandle({
    required this.nowMs,
    this.period = const Duration(seconds: 1),
  });

  
  /// 端末の現在時刻を Unix エポックからのミリ秒で返します。
  static int localNowMs() => DateTime.now().millisecondsSinceEpoch;

  
  
  
  /// [expiresAtMs] までの正の端数秒を切り上げ、期限以降は 0 を返します。
  int _calcRemainingSec(int expiresAtMs) {
    final diffMs = expiresAtMs - nowMs();
    final sec = (diffMs / 1000.0).ceil();
    return max(0, sec);
  }

  
  
  
  /// 期限を [expiresAtMs] に差し替えて即座に再計算し、残り秒数が変われば [onChanged] へ通知します。
  ///
  /// `null` または到達済みの期限では周期計時を停止します。動作中のタイマーは作り直さず、周期通知にはタイマー作成時のコールバックを使います。
  void sync({required int? expiresAtMs, required OnChanged onChanged}) {
    
    _expiresAtMs = expiresAtMs;

    if (expiresAtMs == null) {
      
      stop();
      _emitIfChanged(0, onChanged);
      return;
    }

    
    final initial = _calcRemainingSec(expiresAtMs);
    _emitIfChanged(initial, onChanged);

    if (initial <= 0) {
      
      stop();
      return;
    }

    
    _timer ??= Timer.periodic(period, (_) {
      final exp = _expiresAtMs;
      if (exp == null) {
        
        stop();
        _emitIfChanged(0, onChanged);
        return;
      }

      final rem = _calcRemainingSec(exp);
      _emitIfChanged(rem, onChanged);
      if (rem <= 0) stop();
    });
  }

  
  /// 前回の通知と異なる [value] を記録してから [onChanged] を呼びます。
  void _emitIfChanged(int value, OnChanged onChanged) {
    if (_lastEmitted == value) return;
    _lastEmitted = value;
    onChanged(value);
  }

  
  /// 周期タイマーのみを取り消します。期限と直前に通知した秒数は保持します。
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  
  /// 所有者が表示を破棄するときに周期タイマーを停止します。
  void dispose() => stop();
}
