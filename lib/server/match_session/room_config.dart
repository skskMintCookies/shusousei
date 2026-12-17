// マッチング待機、試合の進行、セッションの期限判定で参照するホスト側の設定です。



/// 期限タイマーと部屋の期限走査で使う時間、および試合数の上限です。
class RoomConfig {
  
  /// 選択開始から確定配置の提出期限までの時間です。
  static const turnTimeout = Duration(seconds: 90);

  
  /// 一方の席だけが準備を完了してから、その準備を取り消すまでの待ち時間です。
  static const readyWait = Duration(seconds: 60);

  

  /// 続行するターンで両席の演出完了通知を待つ時間です。
  static const revealSyncTimeout = Duration(seconds: 30);

  
  /// 両席が揃っていないセッションを期限判定する、部屋作成時からの時間です。
  static const roomIdleBeforeJoin = Duration(minutes: 5);

  
  /// 両席が揃ったロビーまたは試合後の部屋を期限判定する、最終操作からの時間です。
  static const roomIdleAfterBothJoined = Duration(minutes: 5);

  
  /// シリーズ開始時刻と個別試合の開始時刻の両方に適用する上限時間です。
  static const hardCap = Duration(minutes: 30);


  
  /// 試合開始前にセッション内の開始済み試合数と比較する上限です。
  static const maxMatches = 5;

  
  /// 期限走査の間隔として定義された時間です。
  ///
  /// この値自体は走査を起動しません。
  static const sweepInterval = Duration(seconds: 5);

  
  /// 待機者を期限走査で待機列から外すまでの経過時間です。
  static const matchmakingWaitTimeout = Duration(seconds: 120);

  
  /// 時間上限を検出してから部屋の接続を閉じるまでの猶予です。
  static const closeAfterCapDelay = Duration(seconds: 5);
}
