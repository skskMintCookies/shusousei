// カタログの JSON オブジェクトを読み取るクライアント側の転送用データです。リポジトリが画面用のカード定義へ写します。



/// JSON のフィールド名と Dart 側の名前を対応付けた、一枚分のカードデータです。
class CardData {

  
  /// 画像と対戦状態をひも付けるカード ID です。
  final String id;

  
  /// 対戦画面で使用するカードの表示名です。
  final String cardName;

  
  /// 通常カードと条件付きカードを区別する文字列です。
  final String cardType; 

  
  /// 効果を識別するコードで、効果がないときは `null` です。
  final String? effectId; 

  
  /// 効果の表示名で、効果がないときは `null` です。
  final String? effectName; 

  
  /// 相性判定に用いる属性と共通の識別コードです。
  final String attrId; 

  
  /// 属性の表示名です。
  final String attrName; 

  
  /// 一枚分の識別子と名称を保持します。種別と効果の組み合わせは検査しません。
  const CardData({
    required this.id,
    required this.cardName,
    required this.cardType,
    required this.effectId,
    required this.effectName,
    required this.attrId,
    required this.attrName,
  });

  
  /// [json] のスネークケースのキーから一枚分の定義を読み取ります。
  ///
  /// 効果の二項目は欠落または `null` を許容します。それ以外の必須文字列がない場合や、値の型が合わない場合は型変換に失敗します。
  factory CardData.fromJson(Map<String, dynamic> json) {
    return CardData(
      id: json['id'] as String,
      cardName: json['card_name'] as String,
      cardType: json['card_type'] as String,
      effectId: json['effect_id'] as String?,
      effectName: json['effect_name'] as String?,
      attrId: json['attr_id'] as String,
      attrName: json['attr_name'] as String,
    );
  }

  
  /// 種別が `conditional` と完全一致するかどうかです。効果が発動する条件の判定ではありません。
  bool get isConditional => cardType == 'conditional';
}
