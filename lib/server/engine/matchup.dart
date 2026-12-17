// ターン解決で使う属性相性表と、片方の席から見た枠の勝敗を定義します。


import 'types.dart';


/// [attacker] と [defender] の属性 ID を比較し、攻撃側から見た 1 枠の結果を返します。
///
/// どちらかが `AROMA`、または ID が一致すれば引き分けです。その他の組では
/// 攻撃側の勝ち相手として表に載っている場合だけ勝ちとし、未知の組も負けとして扱います。
SlotResult matchup(String attacker, String defender) {
  
  if (attacker == 'AROMA' || defender == 'AROMA') return SlotResult.draw;

  
  if (attacker == defender) return SlotResult.draw;

  
  
  
  
  
  
  
  
  
  
  
  
  const winPairs = <String, Set<String>>{
    'HIALC': {'LOALC', 'SWEET'},
    'LOALC': {'DRY', 'SWEET'},
    'DRY': {'HIALC', 'SHARP'},
    'SWEET': {'DRY', 'SHARP'},
    'SHARP': {'HIALC', 'LOALC'},
  };

  
  final winsAgainst = winPairs[attacker];

  
  
  
  
  if (winsAgainst != null && winsAgainst.contains(defender)) {
    return SlotResult.win;
  }

  
  return SlotResult.lose;
}
