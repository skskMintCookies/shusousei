// 対戦エンジンが更新する試合の状態です。セッションの公開状態は、この状態を受信側の席に応じて変換します。


import '../models/card_data.dart';


/// 捨てたカードの ID、捨てたターン、相手に対する公開範囲を組にした記録です。
class DiscardEntry {
  
  /// 捨てたカードをカタログで引く ID です。
  ///
  /// 相手に伏せる場合も内部では保持します。
  final String cardId;

  
  /// 相手の捨て札表示でこのカードの ID を隠すかどうか。
  final bool isBlindForOpponent;

  
  /// このカードを捨てたターン番号（1 始まり）です。
  final int turnIndex;

  
  /// 捨て札へ追加した時点のカードと公開条件を保持します。
  const DiscardEntry({
    required this.cardId,
    required this.isBlindForOpponent,
    required this.turnIndex,
  });
}


/// 片方の席のライフ、カードの所在、連続した提出期限切れの回数です。
class PlayerState {
  
  /// 残りライフです。
  ///
  /// 新しい試合では 5 から始まり、被ダメージ適用時に 0 を下限として更新します。
  int life;

  
  /// 山札のカード ID です。
  ///
  /// 末尾が次に引くカードです。
  final List<String> deck;

  
  /// 現在選択できる手札のカード ID です。
  ///
  /// ターン解決時に未使用分も捨てます。
  final List<String> hand;

  
  /// 捨て札の追加順の記録です。
  ///
  /// 各ターンとも配置したカードが未使用分より先に入ります。
  final List<DiscardEntry> discard;

  
  /// この席が確定配置を出さずに期限を迎えた連続回数です。
  ///
  /// 手動提出の受理で 0 に戻ります。
  int consecutiveTimeouts;

  
  /// 受け取った山札・手札・捨て札のリストをそのまま試合中の更新対象にします。
  PlayerState({
    required this.life,
    required this.deck,
    required this.hand,
    required this.discard,
    required this.consecutiveTimeouts,
  });

  
  /// 山札・手札・捨て札の各リストを複製し、変更できない捨て札項目は共有します。
  PlayerState copy() => PlayerState(
        life: life,
        deck: List.of(deck),
        hand: List.of(hand),
        discard: List.of(discard),
        consecutiveTimeouts: consecutiveTimeouts,
      );
}


/// 開始から終了までホスト側に保持する、両席共通の試合状態です。
class GameState {
  
  /// 現在のターン番号です。
  ///
  /// 1 から始まり、解決後も試合が続く場合だけ進みます。
  int turn;

  
  /// 山札・手札・配置で使う ID をカード定義へ対応付ける表です。
  final Map<String, CardData> cardsById;

  
  /// マッチングで A 席となったプレイヤーの状態です。
  final PlayerState a;

  
  /// マッチングで B 席となったプレイヤーの状態です。
  final PlayerState b;

  
  /// 勝敗の裁定を終えたかどうか。
  ///
  /// 引き分けでも終了時は `true` です。
  bool finished;

  
  /// 勝った席の通信値（`A` または `B`）です。
  ///
  /// `null` は未決着または終了時の引き分けです。
  String? winner;

  
  /// カード定義と両席の可変状態を、指定したターンと勝敗に結び付けます。
  GameState({
    required this.turn,
    required this.cardsById,
    required this.a,
    required this.b,
    required this.finished,
    required this.winner,
  });

  
  /// 両席の状態を複製し、カード定義のマップは元の状態と共有します。
  GameState copy() => GameState(
        turn: turn,
        cardsById: cardsById,
        a: a.copy(),
        b: b.copy(),
        finished: finished,
        winner: winner,
      );
}
