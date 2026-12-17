// 対戦盤面の1枠の描画。未配置、相手の非公開カード、IDが判明したカードを別の表示にします。


import 'package:flutter/material.dart';
import 'card_image.dart';


/// 配置情報の開示範囲に応じて空き枠または [CardImage] を表示します。
///
/// カードが置かれていることと、IDが判明していることを区別します。
class CardSlot extends StatelessWidget {
  
  /// この枠のカードID。
  ///
  /// `null` または空文字列はIDがないことを示し、占有状態とは別に扱います。
  final String? cardId;

  
  /// IDが判明したカードを裏向きに表示するかどうか。
  final bool faceDown;

  
  
  
  /// IDなしでも配置済みとして裏面を表示するかどうか。
  ///
  /// 偽ならIDのない枠は空き枠です。
  final bool occupiedWhenUnknown;

  
  /// カードのID・向き・未知のカードの占有状態を受け取ります。
  const CardSlot({
    super.key,
    required this.cardId,
    required this.faceDown,
    this.occupiedWhenUnknown = false,
  });

  
  @override
  Widget build(BuildContext context) {
    if (cardId == null || cardId!.isEmpty) {
      if (occupiedWhenUnknown) {
        return CardImage(
          cardId: null,
          faceDown: true,
        );
      }
      return const _EmptySlot();
    }

    
    return CardImage(
      cardId: cardId,
      faceDown: faceDown,
    );
  }
}


/// 画像や裏面と区別できるよう、カードが未配置の領域を二重の枠で示します。
class _EmptySlot extends StatelessWidget {
  
  const _EmptySlot();

  
  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.lightBlueAccent.withValues(alpha: 0.18),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.30),
              width: 2,
            ),
          ),
        ),

        Padding(
          padding: const EdgeInsets.all(10),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.70),
                width: 2,
              ),
            ),
          ),
        ),

        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            height: 12,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.cyanAccent.withValues(alpha: 0.45),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
