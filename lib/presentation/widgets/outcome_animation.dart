// 盤面の1枚に付ける枠単位の勝敗演出。判定済みの結果と再生番号を受け取り、カードを視覚的に変形します。


import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/value_objects/slot_result.dart';


/// カードの持ち主から見た枠の勝敗に応じて、押し出し・分割・横揺れを切り替えます。
///
/// 通常のカード表示は [child] が担い、この部品は試合状態やライフを変更しません。
class OutcomeAnimatedCard extends StatefulWidget {
  
  /// 勝敗が示された枠のカード表示。
  final Widget child;

  
  /// このカードの持ち主から見た枠の結果。
  ///
  /// 相手視点への反転は呼び出し元が行います。
  final SlotResult result;

  
  
  /// 結果に応じた変形を表示するかどうか。
  ///
  /// 偽なら通常のカードだけを返します。
  final bool play;

  
  /// 同じ枠の演出を区別する再生番号。
  ///
  /// 更新時に [play] が真で前回再生した番号と違えば開始します。
  final int seq;

  /// 結果と表示指示を、演出を掛ける [child] に関連付けます。
  const OutcomeAnimatedCard({
    super.key,
    required this.result,
    required this.play,
    required this.seq,
    required this.child,
  });

  @override
  State<OutcomeAnimatedCard> createState() => _OutcomeAnimatedCardState();
}

/// 各勝敗表現に同じ進捗を供給し、再構築だけでは同じ番号の演出を繰り返さない状態。
class _OutcomeAnimatedCardState extends State<OutcomeAnimatedCard>
    with SingleTickerProviderStateMixin {
  
  /// 勝敗演出の進捗。
  ///
  /// 状態の破棄時に解放します。
  late final AnimationController _c;

  
  
  /// 直近に開始した再生番号。
  ///
  /// 初期構築では再生せず、親の更新時に比較します。
  int _lastSeq = -1;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
  }

  @override
  void didUpdateWidget(covariant OutcomeAnimatedCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.play && widget.seq != _lastSeq) {
      
      
      _lastSeq = widget.seq;
      
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose(); 
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    
    if (!widget.play) return widget.child; 

    
    switch (widget.result) {
      case SlotResult.win:
        return _WinPop(controller: _c, child: widget.child);
      case SlotResult.lose:
        return _LoseShatter(controller: _c, child: widget.child);
      case SlotResult.draw:
        return _DrawShake(controller: _c, child: widget.child);
    }
  }
}


/// カードを一時的に拡大・傾斜させて勝った枠を示します。
class _WinPop extends StatelessWidget {
  final Animation<double> controller;

  final Widget child;

  const _WinPop({required this.controller, required this.child});

  @override
  Widget build(BuildContext context) {
    
    
    
    final curved = CurvedAnimation(parent: controller, curve: Curves.easeOutBack);

    
    
    
    return AnimatedBuilder(
      animation: curved,
      child: child,
      builder: (context, child) {
        final t = curved.value;

        
        
        final push = math.sin(math.pi * t).clamp(0.0, 1.0);

        
        
        final z = -22.0 * push; 
        final tiltX = -0.28 * push; 
        final scale = 1.0 + 0.06 * push; 

        final m = Matrix4.identity()
          ..setEntry(3, 2, 0.0012)
          ..translateByDouble(0.0, 0.0, z, 1.0)
          ..rotateX(tiltX);

        return Transform(
          alignment: Alignment.center,
          transform: m,
          child: Transform.scale(scale: scale, child: child),
        );
      },
    );
  }
}


/// 敗北したカードの左右を離して薄くし、中央に分割線を重ねます。
class _LoseShatter extends StatelessWidget {
  final Animation<double> controller;
  final Widget child;

  const _LoseShatter({required this.controller, required this.child});

  @override
  Widget build(BuildContext context) {
    
    
    
    
    
    final curved = CurvedAnimation(
      parent: controller,
      curve: Curves.easeInOutCubic,
    );

    
    
    
    return AnimatedBuilder(
      animation: curved,
      builder: (context, _) {
        
        final t = curved.value;

        
        
        
        
        
        
        
        
        
        
        final p = ((t - 0.15) / 0.85).clamp(0.0, 1.0);

        
        if (p == 0.0) return child;

        
        
        
        final fade = (1.0 - p).clamp(0.0, 1.0);

        
        
        
        final gap = 18.0 * p;

        
        return Opacity(
          
          opacity: fade,
          child: Stack(
            alignment: Alignment.center,
            children: [
              
              _half(child, isLeft: true, dx: -gap, p: p),
              _half(child, isLeft: false, dx: gap, p: p),

              
              
              Positioned.fill(
                child: IgnorePointer(
                  child: Opacity(
                    opacity: (0.35 * p).clamp(0.0, 0.35),
                    child: Align(
                      alignment: Alignment.center,
                      child: Container(width: 2, color: Colors.black54),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// [child] の左右どちらかを切り抜き、分離の進捗 [p] と水平変位 [dx] に応じて動かします。
  Widget _half(
    Widget child, {
    required bool isLeft,
    required double dx,
    required double p,
  }) {
    
    
    
    
    final angle = (isLeft ? -1 : 1) * 0.08 * p;

    
    
    
    
    final rotAlign = isLeft ? Alignment.centerRight : Alignment.centerLeft;

    
    
    
    
    return ClipRect(
      child: Align(
        alignment: isLeft ? Alignment.centerLeft : Alignment.centerRight,
        widthFactor: 0.5,
        child: Transform.translate(
          
          
          
          offset: Offset(dx, 0),
          child: Transform.rotate(
            alignment: rotAlign,
            angle: angle,
            child: child,
          ),
        ),
      ),
    );
  }
}


/// 時間とともに振幅の減る横揺れで、枠が引き分けだったことを示します。
class _DrawShake extends StatelessWidget {
  final Animation<double> controller;
  final Widget child;

  const _DrawShake({required this.controller, required this.child});

  @override
  Widget build(BuildContext context) {
    
    final curved = CurvedAnimation(parent: controller, curve: Curves.easeOut);

    
    
    
    
    
    
    
    
    
    
    
    return AnimatedBuilder(
      animation: curved,
      child: child,
      builder: (context, child) {
        final t = curved.value;

        
        
        
        
        final dx = math.sin(2 * math.pi * 2 * t) * 2.5 * (1 - t);

        
        
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
    );
  }
}
