// オンライン対戦の公開・結果演出で、コントローラーの待機と表示部品の再生に使う定数をまとめます。



/// 公開前のカットインの標準再生時間。
///
/// コントローラーも前待機に続いてこの時間だけ待ちます。
const Duration kTurnRevealCutInDuration = Duration(milliseconds: 900);


/// カットインを有効にした後、コントローラーが標準再生時間の待機に入るまでの間隔。
const Duration kTurnRevealCutInPreDelay = Duration(milliseconds: 80);


/// カットインを非表示にしてから最初の枠の反転を始めるまでの待機時間。
const Duration kTurnRevealCutInFadeOutDelay = Duration(milliseconds: 60);


/// カットイン部品が開始要求を受けてから、要求がまだ有効か確認して再生するまでの遅延。
const Duration kTurnRevealCutInStartDelay = Duration(milliseconds: 1);


/// カットイン1回で生成する火花の個数。
const int kTurnRevealCutInSparkCount = 26;


/// 公開中の1枠で裏面から表面に切り替える反転の再生時間。
const Duration kOnlineMatchFlipCardDuration = Duration(milliseconds: 420);


/// 各枠の勝敗を表示した後、次の枠の公開または公開処理の終了に進むまでの間隔。
const Duration kTurnResultRevealGap = Duration(milliseconds: 1000);


/// 公開完了を処理した後、保留中のターン更新を画面に反映するまでの待機時間。
const Duration kTurnResultRevealFinalizeDelay = Duration(milliseconds: 1000);


/// 各枠をコントローラーの勝敗演出中の集合から取り除くまでの待機時間。
const Duration kOutcomeAnimationStopDelay = Duration(milliseconds: 470);


/// 同じ公開処理・枠・再生番号の反転完了通知を待つ上限。
///
/// 超過すると待機はタイムアウトします。
const Duration kFlipWaitTimeout = Duration(seconds: 3);


/// 盤面の勝敗バッジの表示を切り替える時間。
const Duration kOnlineMatchResultBadgeSwitchDuration = Duration(milliseconds: 220);


/// 勝敗バッジの拡大演出の開始倍率。
///
/// 終了倍率は等倍です。
const double kOnlineMatchResultBadgeScaleBegin = 0.85;


/// 捨て札一覧でカードの長押しをプレビューと判定するまでの時間。
const Duration kOnlineMatchLongPressPreviewDelay = Duration(milliseconds: 50);


/// 試合終了時の勝利・敗北・引き分け演出の標準再生時間。
const Duration kOnlineMatchMatchResultCinematicDuration =
    Duration(milliseconds: 1200);


/// 試合終了への切り替わりを検知してから結果演出を開始するまでの遅延。
const Duration kOnlineMatchMatchResultStartDelay = Duration(milliseconds: 220);


/// 試合に勝利したときに生成する紙吹雪の個数。
const int kOnlineMatchMatchResultParticlesVictoryCount = 44;


/// 敗北または引き分けのときに生成する破片の個数。
const int kOnlineMatchMatchResultParticlesNonVictoryCount = 36;
