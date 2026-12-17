// 対戦画面のカード配置位置を表します。座席によらず、位置の添字と公開演出の順番は別に扱います。



/// 自分側と相手側の各段に共通する、左・中央・右のカード配置枠（スロット）です。
enum Slot {
  
  
  left,

  
  
  mid,

  
  
  right,
}


/// スロットを左・中央・右の結果列の添字に対応付ける拡張です。
///
/// 列挙値には元から [Enum.index] があるため、通常の `slot.index` は宣言順の添字です。
/// `SlotIndex(slot).index` と明示した場合は、以下の対応表を使います。
extension SlotIndex on Slot {
  
  
  
  
  
  /// 左を 0、中央を 1、右を 2 とする位置番号です。
  int get index {
    
    switch (this) {
      case Slot.left:
        
        return 0;
      case Slot.mid:
        
        return 1;
      case Slot.right:
        
        return 2;
    }
  }
}
