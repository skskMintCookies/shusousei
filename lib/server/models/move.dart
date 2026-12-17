// クライアントの確定要求と、時間切れ時の自動選択を同じ配置としてエンジンに渡します。



/// 片方の席が一つのターンに出す左・中央・右のカード ID の組です。
///
/// 枠の重複と手札への所属は生成時ではなく、両席の配置を解決するときに検査します。
class Move {

  
  
  /// 左枠で相手の左枠と比較するカードの ID です。
  final String left;

  
  
  /// 中央枠で相性と効果を判定するカードの ID です。
  final String mid;

  
  
  /// 右枠で相手の右枠と比較するカードの ID です。
  final String right;

  
  /// 各枠への割り当てを、並べ替えや検証を行わずに保持します。
  const Move({
    required this.left,
    required this.mid,
    required this.right,
  });

  
  
  
  
  
  /// 相性判定と捨て札への追加に使う、左・中央・右の順の ID です。
  Iterable<String> get ids => [left, mid, right];
}
