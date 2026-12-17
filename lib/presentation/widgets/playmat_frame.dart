// 対戦画面で盤面の周囲に置くプレイマットの外枠。外側の影と、内側の角丸の描画領域を分けます。


import 'package:flutter/material.dart';


/// 画面幅から余白を決め、[child] を半透明の角丸の盤面に収めます。
class PlaymatFrame extends StatelessWidget {
  
  /// 枠内の余白に収める盤面。
  ///
  /// 枠は対戦状態を参照しません。
  final Widget child;

  /// 装飾を適用する盤面を受け取ります。
  const PlaymatFrame({super.key, required this.child});

  
  @override
  Widget build(BuildContext context) {
    
    final width = MediaQuery.sizeOf(context).width;

    
    
    
    // 縦横どちらの余白も画面幅を基準にし、それぞれの上下限を超えない範囲で変化させます。
    final horizontalMargin = (width * 0.03).clamp(12.0, 24.0);

    
    
    
    final verticalMargin = (width * 0.018).clamp(10.0, 18.0);

    
    const radius = 24.0;

    return Container(
      
      margin: EdgeInsets.symmetric(
        horizontal: horizontalMargin,
        vertical: verticalMargin,
      ),

      decoration: BoxDecoration(
        
        borderRadius: BorderRadius.circular(radius),

        
        
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.38),
            blurRadius: 28,
            offset: const Offset(0, 18),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),

      child: ClipRRect(
        
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,

              
              
              colors: [
                Colors.white.withValues(alpha: 0.060),
                Colors.white.withValues(alpha: 0.035),
              ],
            ),

            
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.09),
              width: 1,
            ),
          ),

          
          child: child,
        ),
      ),
    );
  }
}
