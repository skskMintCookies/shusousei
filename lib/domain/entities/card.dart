// 受信カタログから作るカード定義です。画面側は対戦状態に含まれるカード ID をこの定義に対応付けます。



/// 表示名、属性、条件付き効果をひとまとめにしたクライアント側のカード定義です。
///
/// 手札や配置など、対戦中に変化する状態は含みません。
class CardEntity {

  
  /// 手札やスロットのカードをカタログと表面画像に対応付ける ID です。
  final String id;

  
  /// 画面表示用のカード名です。
  final String cardName;

  
  /// カタログ上の種別です。同梱データでは `normal` または `conditional` です。
  final String cardType; 

  
  /// 効果を識別するコードです。同梱データで効果を持たないカードは `null` です。
  final String? effectId; 

  
  /// 効果の表示名です。効果を持たないカードでは `null` です。
  final String? effectName; 

  
  /// 属性を識別するコードで、表示用の [attrName] と区別します。
  final String attrId; 

  
  /// 属性コード [attrId] に対応する表示名です。
  final String attrName; 

  
  /// カタログから読み取った識別子と表示用の値を、検証や正規化をせずに保持します。
  const CardEntity({
    required this.id,
    required this.cardName,
    required this.cardType,
    required this.effectId,
    required this.effectName,
    required this.attrId,
    required this.attrName,
  });

}
