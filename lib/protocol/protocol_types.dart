// クライアントとホストのサーバーが、JSON メッセージの type を照合するための識別子です。



/// クライアントからホストへ渡す要求の種類です。
class IncomingTypes {
  
  
  
  
  
  
  /// 名前・合言葉・プロトコル版を指定するマッチング要求です。
  static const match = 'match';

  /// 自席の準備完了を知らせる要求です。
  static const ready = 'ready';
  /// 現在のターンと各枠の選択途中のカード ID を送る要求です。
  static const draftMove = 'draft_move';
  /// 現在のターンと左・中央・右の確定配置を送る要求です。
  static const submitMove = 'submit_move';
  /// 待機またはセッションを離脱し、接続の終了を求める要求です。
  static const leave = 'leave';

  /// 次に選択するターン番号を添えて、結果演出の終了を知らせる要求です。
  static const revealDone = 'reveal_done';

  
  /// 進行中の試合を相手席の勝利として終了する要求です。
  static const forfeit = 'forfeit';

  
  /// カード一覧、または既知の版から変更がない旨を照会する要求です。
  static const requestCardCatalog = 'request_card_catalog';
}


/// クライアントが受け取るカタログ・対戦状態・終了通知などの種類です。
class OutgoingTypes {
  /// カタログの版とカード一覧、または変更なしの通知です。
  static const cardCatalog = 'card_catalog';

  
  
  
  
  
  /// マッチング成立時にセッション ID と受信側の席を伝える通知です。
  static const sessionJoined = 'session_joined';

  
  /// 同じ条件の相手が現れるまで待機列に登録されたことを示す通知です。
  static const matchWaiting = 'match_waiting';

  /// 受信側の席から見えるロビーまたは試合の状態です。
  static const state = 'state';
  /// 一方の席だけが準備完了のまま待機期限に達したことを示す通知です。
  static const readyWaitExpired = 'ready_wait_expired';
  /// 解決したターンの両者の配置、各枠の勝敗、ダメージ内訳です。
  static const turnResult = 'turn_result';
  /// 勝者または引き分けと、受信側から見た最終状態です。
  static const gameOver = 'game_over';
  /// 勝敗を付けずに試合を無効とし、ロビー状態に戻した通知です。
  static const noContest = 'no_contest';
  /// 受信要求の不備や接続・セッションの終了理由などを伝える通知です。
  static const error = 'error';
}
