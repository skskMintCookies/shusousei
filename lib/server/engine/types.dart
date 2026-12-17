// エンジンによる枠の勝敗と、セッションがターン結果として配信するダメージの内訳です。






/// 1 枠の勝ち・負け・引き分けを、その席の視点で示す値です。
///
/// ターン結果では列挙順の番号（勝ち 0・負け 1・引き分け 2）を送るため、
/// クライアント側の列挙順と対応します。
enum SlotResult { win, lose, draw }






/// [r] を勝ち「○」、負け「×」、引き分け「＝」の記号に対応付けます。
String slotResultToSymbol(SlotResult r) {
  switch (r) {
    case SlotResult.win:
      return '○';
    case SlotResult.lose:
      return '×';
    case SlotResult.draw:
      return '＝';
  }
}


/// 解決済みの 1 ターンについて、両席の枠の判定とダメージ計算を記録した結果です。
class TurnResolution {
  
  /// 解決したターンの番号です。
  ///
  /// 試合が続く場合、更新後の試合状態の番号とは異なります。
  final int turnNumber;

  
  /// 左・中央・右の順に並ぶ A 席の視点での勝敗です。
  final List<SlotResult> aSlotResults; 

  
  /// 左・中央・右の順に並ぶ B 席の視点での勝敗です。
  final List<SlotResult> bSlotResults;

  
  /// A 席が勝った枠の数です。
  ///
  /// 効果計算前の対 B 席ダメージです。
  final int baseDamageA;

  
  /// B 席が勝った枠の数です。
  ///
  /// 効果計算前の対 A 席ダメージです。
  final int baseDamageB;

  
  /// A 席の中央効果で与ダメージに加算した点数です。
  final int bonusDamageA;

  
  /// B 席の中央効果で与ダメージに加算した点数です。
  final int bonusDamageB;

  
  /// A 席の中央効果で B 席からの被ダメージを軽減する点数です。
  final int reductionA;

  
  /// B 席の中央効果で A 席からの被ダメージを軽減する点数です。
  final int reductionB;

  
  /// [baseDamageA] に [bonusDamageA] を加え、[reductionB] を引いた 0 以上の対 B 席ダメージです。
  final int finalDamageA; 

  
  /// [baseDamageB] に [bonusDamageB] を加え、[reductionA] を引いた 0 以上の対 A 席ダメージです。
  final int finalDamageB; 

  
  /// 同じターンの両席の結果を、効果適用前後の内訳とともに保持します。
  const TurnResolution({
    required this.turnNumber,
    required this.aSlotResults,
    required this.bSlotResults,
    required this.baseDamageA,
    required this.baseDamageB,
    required this.bonusDamageA,
    required this.bonusDamageB,
    required this.reductionA,
    required this.reductionB,
    required this.finalDamageA,
    required this.finalDamageB,
  });
}
