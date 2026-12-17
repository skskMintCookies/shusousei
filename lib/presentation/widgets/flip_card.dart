// 盤面でカードの裏面を表面に切り替える反転演出。再生番号を含む完了通知をコントローラーの公開待ちに返します。


import 'dart:math' as math;

import 'package:flutter/material.dart';


/// 1枚のカードを裏面から表面へ半回転させ、対応する公開回の完了を通知します。
class FlipCard extends StatefulWidget {
  
  /// 反転の後半で表示するカードの表面。
  final Widget front;

  
  /// 待機中および反転の前半で表示するカードの裏面。
  final Widget back;

  
  /// 反転を再生するかどうか。
  ///
  /// 偽に戻ると進捗を先頭に戻します。
  final bool play;

  
  /// どの反転に対する指示・完了かを識別する番号。
  ///
  /// 同じ部品で新しい番号を受け取ると進捗を戻します。
  final int revealSeq;

  
  /// 半回転に要する再生時間。
  final Duration duration;

  
  /// 反転し終えた [revealSeq] の通知先。
  ///
  /// 未指定なら通知しません。
  final void Function(int revealSeq)? onCompleted;

  
  /// 反転前後の表示と公開側が割り当てた再生番号を受け取ります。
  const FlipCard({
    super.key,
    required this.front,
    required this.back,
    required this.play,
    required this.revealSeq,
    this.duration = const Duration(milliseconds: 420),
    this.onCompleted,
  });

  @override
  State<FlipCard> createState() => _FlipCardState();
}


/// 反転の進捗と再生・通知済みの番号を、ウィジェット更新をまたいで保持します。
class _FlipCardState extends State<FlipCard>
    with SingleTickerProviderStateMixin {
  
  
  /// 0の裏面から1の表面へ進む反転用コントローラー。
  late final AnimationController _c;

  
  /// 最後に反映した再生番号。
  ///
  /// 番号の変化と単なる再構築を区別します。
  int _lastSeq = -1;

  
  /// 直近の完了通知に含めた再生番号。
  ///
  /// 同じ番号を続けて通知しないために使います。
  int _lastCompletedNotifiedSeq = -1;

  
  
  /// 初回の再生指示を反映し、終端に達すると現在の公開回を通知するリスナーを登録します。
  @override
  void initState() {
    super.initState();
    
    _c = AnimationController(vsync: this, duration: widget.duration);

    
    
    
    _c.addStatusListener((status) {
      if (status != AnimationStatus.completed) return;
      _notifyCompletedIfNeeded();
    });

    
    _lastSeq = widget.revealSeq;

    
    if (widget.play) {
      _c.forward(from: 0);
    } else {
      
      _c.value = 0;
    }
  }

  
  /// 取り付け中かつ再生中で通知先があり、直近と異なる番号の場合だけ反転完了を伝えます。
  void _notifyCompletedIfNeeded() {
    if (!mounted) return;
    if (!widget.play) return;
    final cb = widget.onCompleted;
    if (cb == null) return;

    final seq = widget.revealSeq;
    if (_lastCompletedNotifiedSeq == seq) return;
    _lastCompletedNotifiedSeq = seq;
    cb(seq);
  }

  
  /// 再生番号の更新または再生への切り替えで先頭から開始し、停止への切り替えで裏面に戻します。
  @override
  void didUpdateWidget(covariant FlipCard oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.duration != oldWidget.duration) {
      _c.duration = widget.duration;
    }

    
    final seqChanged = widget.revealSeq != _lastSeq;

    
    final playBecameTrue = widget.play && !oldWidget.play;

    
    if (seqChanged) {
      
      _lastSeq = widget.revealSeq;
      
      if (widget.play) {
        _c.forward(from: 0);
      } else {
        
        _c.value = 0;
      }
      return;
    }

    
    if (playBecameTrue) {
      _c.forward(from: 0);
    }

    
    if (!widget.play && oldWidget.play) {
      
      _c.value = 0;
    }
  }

  
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  
  @override
  Widget build(BuildContext context) {
    
    
    
    

    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        
        final t = _c.value;

        
        
        
        
        
        // 半回転の中央で面を切り替えます。表面側をさらに半回転させ、文字が鏡像になるのを避けます。
        final rot = math.pi * t;

        
        
        final isBack = rot < (math.pi / 2);

        
        
        final m = Matrix4.identity()
          
          
          
          
          
          
          ..setEntry(3, 2, 0.0016)

          
          ..rotateY(rot);

        
        
        final front = Transform(
          alignment: Alignment.center,

          
          transform: Matrix4.identity()..rotateY(math.pi),
          child: widget.front,
        );

        
        
        
        
        
        return Transform(
          alignment: Alignment.center,
          transform: m,
          child: isBack ? widget.back : front,
        );
      },
    );
  }
}
