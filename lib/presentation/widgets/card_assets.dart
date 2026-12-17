// プレゼンテーション層のカード画像パス。盤面・手札・プレビュー・演出が同じアセットを指定するための対応表です。



/// カードIDと共通裏面を、アセットバンドル内の WebP 画像のパスに対応付けます。
class CardAssets {
  
  /// 表面画像をカードIDと同名のファイルとして配置するディレクトリ。
  static const String _frontDir = 'assets/images/cards/front';

  
  /// IDを開示しない表示や公開演出で用いる共通裏面のアセットパス。
  static const String back = 'assets/images/cards/back/cards_back.webp';

  
  /// [cardId] をファイル名にした表面画像のパスを返します。
  ///
  /// 画像の登録や存在の確認は行いません。
  static String front(String cardId) => '$_frontDir/$cardId.webp';
}