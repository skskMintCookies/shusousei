// セッションの終了・操作拒否などを伝える日本語の理由文です。通信イベントの種別とは別の値として扱います。


/// 部屋を作成してから両席が揃わないまま期限に達した場合の終了理由です。
const String roomIdleBeforeJoin = '参加者が揃わないまま一定時間が経過したため、対戦を終了しました。';

/// 両席が揃ったロビーまたは試合後の無操作による終了理由です。
const String roomIdleAfterJoin = '参加後に一定時間操作がなかったため、対戦を終了しました。';

/// シリーズの時間上限を検出した場合の裁定・部屋終了通知の理由です。
const String seriesTimeCap = '連戦の上限時間に達したため、引き分けとして終了しました。';

/// 個別試合の時間上限を検出した場合の裁定・部屋終了通知の理由です。
const String matchTimeCap = '1試合の上限時間に達したため、引き分けとして終了しました。';

/// 試合状態がない部屋での切断による終了理由です。
const String disconnectBeforeStart = '試合開始前に接続が切断されたため、対戦を終了しました。';

/// 第 1 ターンの条件を満たす切断を無効試合とする理由です。
const String earlyDisconnectNoContest = '試合開始直後に切断されたため、無効試合として扱いました。';

/// 無効試合に該当しない切断で相手席を勝者にする際の理由です。
const String disconnectForfeit = '切断から復帰しなかったため、切断した側の敗北としました。';

/// 同じ席の連続した提出期限切れで相手席を勝者にする理由です。
const String timeoutForfeit = '連続タイムアウトのため、タイムアウトした側の敗北としました。';

/// 演出完了の待機期限による理由です。
///
/// 両席とも未応答なら引き分けでも同じ文言を使います。
const String revealSyncForfeit = '結果演出の同期が成立しなかったため、応答のない側の敗北としました。';

/// 開始済み試合数が上限に達し、試合を開始しない場合の通知です。
const String maxMatchesReached = 'この対戦での試合上限に達しました。再度マッチングしてください。';

/// セッション未検出を表す文言です。
const String roomNotFound = '対戦セッションが見つかりません。';

/// マッチング要求の表示名が未指定または空白だけの場合の通知です。
const String nameIsRequired = '名前を入力してください。';

/// セッション識別子の形式不正を表す文言です。
const String invalidCodeFormat = 'セッションIDが不正です。';

/// セッション識別子の指定漏れを表す文言です。
const String codeIsRequired = 'セッションIDを指定してください。';

/// サーバー用カード定義の読み込み前にマッチングを要求した場合の通知です。
const String cardsNotLoaded = 'カードが読み込まれていません。';

/// マッチング待機列から期限切れの端点を外した際の通知です。
const String matchmakingWaitTimeout = '一定時間マッチングできなかったため、待機を終了しました。';

/// 内部エラーを表す文言です。
const String internalError = '内部エラー';
