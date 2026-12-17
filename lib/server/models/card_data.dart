// カードカタログの各行を、ホストの対戦エンジンが参照するカード定義に対応付けます。



/// サーバーがカード ID から属性と効果を引くためのカード定義です。
class CardData {

  
  /// 山札・手札・配置・捨て札で共通に用いるカード ID です。
  final String id;

  
  /// カタログ上のカードの表示名です。
  final String cardName;

  
  /// カタログ上のカード種別です。
  ///
  /// 効果の発動判定はこの値でなく中央のカードの [effectId] を使います。
  final String cardType; 

  
  /// 中央枠での効果判定に使う識別子です。
  ///
  /// カタログに効果がなければ `null` です。
  final String? effectId; 

  
  /// カタログ上の効果の表示名です。
  ///
  /// 未指定の場合は `null` です。
  final String? effectName; 

  
  /// 枠ごとの相性判定に使う属性 ID です。
  final String attrId; 

  
  /// カタログ上の属性の表示名です。
  final String attrName; 

  
  /// カタログの識別子と表示名を変換せずに保持します。
  const CardData({
    required this.id,
    required this.cardName,
    required this.cardType,
    required this.effectId,
    required this.effectName,
    required this.attrId,
    required this.attrName,
  });

  
  /// カタログのスネークケースのキーからサーバー用の定義を作ります。
  ///
  /// 効果のキーは省略または `null` を許します。それ以外の欠落や各値の型の不一致は
  /// キャスト時の [TypeError] として呼び出し元に伝わります。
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

  
  /// [cardType] がカタログの条件付き種別 `conditional` と一致するかどうか。
  bool get isConditional => cardType == 'conditional';
}
