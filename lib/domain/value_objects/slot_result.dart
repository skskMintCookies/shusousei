// サーバーの位置別判定を対戦画面用の列挙値とアイコンで表現します。

import 'package:flutter/material.dart';


/// 対象の座席から見た、対応する一組のカードの勝敗です。
///
/// 受信側はサーバーの結果番号を宣言順に復元するため、列挙順も通信上の意味を持ちます。
enum SlotResult {
  
  win,

  
  lose,

  
  draw,
}





/// 位置別の結果 [r] を、勝ちは丸、負けは交差線、引き分けは二本線のアイコンに対応付けます。
IconData slotResultToIconData(SlotResult r) {
  switch (r) {
    case SlotResult.win:
      return Icons.circle_outlined;
    case SlotResult.lose:
      return Icons.close;
    case SlotResult.draw:
      return Icons.drag_handle;
      
  }
}
