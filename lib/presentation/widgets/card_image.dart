// 手札・盤面・捨て札のカード画像を描画する共通部品。アセットの選択と読み込み失敗時の代替表示を扱います。


import 'package:flutter/material.dart';

import 'card_assets.dart';


/// [CardAssets] の表面または裏面を表示し、必要に応じて画像に色を重ねます。
class CardImage extends StatelessWidget {
  
  /// 表面画像のファイル名に使うカードID。
  ///
  /// [faceDown] が偽の場合は `null` にできません。
  final String? cardId;

  
  /// カードIDに関係なく共通裏面を表示するかどうか。
  final bool faceDown;

  
  /// 呼び出し元から受け取る角丸の半径。
  ///
  /// この部品自体は画像を角丸に切り抜きません。
  final double borderRadius;

  
  /// 割り当てられた領域への画像の収め方。
  ///
  /// 既定では縦横比を保って全体を収めます。
  final BoxFit fit;

  
  /// アセットの読み込み失敗時に表示する部品。
  ///
  /// 未指定なら疑問符のアイコンを使います。
  final Widget? fallback;

  
  /// 画像の上に重ねる色。
  ///
  /// `null` なら画像だけを返します。
  final Color? overlayColor;

  
  /// [cardId] と [faceDown] から読み込み対象を決める画像部品を作ります。
  const CardImage({
    super.key,
    required this.cardId,
    this.faceDown = false,
    this.borderRadius = 10,

    this.fit = BoxFit.contain,
    this.fallback,
    this.overlayColor,
  });

  
  @override
  Widget build(BuildContext context) {
    
    final String assetPath;

    if (faceDown) {
      
      assetPath = CardAssets.back;
    } else {
      
      assetPath = CardAssets.front(cardId!);
    }

    
    final fallbackWidget =
        fallback ??
        Container(
          
          color: Colors.black12,
          
          child: const Center(child: Icon(Icons.help_outline, size: 28)),
        );

    
    
    
    
    
    

    final image = Image.asset(
      assetPath,
      fit: fit,
      errorBuilder: (_, _, _) => fallbackWidget,
    );

    if (overlayColor == null) {
      return image;
    }

    return Stack(
      children: [
        image,
        Positioned.fill(child: ColoredBox(color: overlayColor!)),
      ],
    );
  }
}
