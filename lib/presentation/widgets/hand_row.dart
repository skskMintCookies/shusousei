// 手札のカードIDを横一列に並べる操作部品。タップ・ドラッグを親へ伝え、拡大表示と入力の後始末を内部で管理します。


import 'dart:async';

import 'package:flutter/material.dart';

import '../../shared/platform/window_focus.dart';

import 'card_image.dart';


/// 手札を横スクロール表示し、配置可能なカードへの操作と、配置状態を問わない長押しプレビューを扱います。
///
/// この部品はカードを手札から削除しません。盤面への配置は、通知を受ける呼び出し元が決めます。
class HandRow extends StatefulWidget {
  /// 手札順、配置済みのID、選択状態を受け取り、操作対象をIDで通知します。
  const HandRow({
    super.key,
    
    required this.hand,
    
    required this.picked,
    
    this.enabled = true,
    
    required this.onTap,
    
    this.selectedId,
    
    this.onDragStarted,
    
    this.onDragEnded,
    
    this.cardWidth = 96,
    
    this.spacing = 8,
    
    this.longPressDelay = const Duration(milliseconds: 180),
  });

  
  /// 手札の表示順を保ったカードID列。
  ///
  /// 空なら手札列を表示しません。
  final List<String> hand;

  
  /// 既に枠に配置したカードのID集合。
  ///
  /// 該当するカードは薄く表示してタップとドラッグを無効にします。
  final Set<String> picked;

  
  /// 未配置カードを操作できるかどうか。
  ///
  /// 偽の間も長押しプレビューは利用できます。
  final bool enabled;

  
  /// 操作可能なカードをタップしたとき、そのIDを渡す通知先。
  final ValueChanged<String> onTap;

  
  /// 選択を強調するカードのID。
  ///
  /// `null` の場合はどのカードも選択表示しません。
  final String? selectedId;

  
  /// ドラッグが成立した時点で対象のカードIDを渡す通知先。
  final ValueChanged<String>? onDragStarted;

  
  /// ドラッグ終了・取り消し時に対象のカードIDを渡す通知先。
  final ValueChanged<String>? onDragEnded;

  
  /// 手札のカードとドラッグ中の画像の幅（論理ピクセル）。
  final double cardWidth;

  
  /// 隣り合う手札の間隔（論理ピクセル）。
  final double spacing;

  
  /// 押下からプレビュー表示を試みるまでの待ち時間。
  ///
  /// ドラッグ開始の長押し時間とは別です。
  final Duration longPressDelay;

  @override
  
  State<HandRow> createState() => _HandRowState();
}


/// ポインターとカードを対応付け、プレビューとドラッグの寿命を画面・ウィンドウの状態に合わせて管理します。
class _HandRowState extends State<HandRow> with WidgetsBindingObserver {
  
  /// ドラッグの強制終了時に変える世代番号。
  ///
  /// ドラッグ部品のキーに含めて作り直します。
  int _dragResetToken = 0;

  
  /// 現在ドラッグ中のカードID。
  ///
  /// ドラッグしていない間は `null` です。
  String? _activeDragId;

  
  /// ドラッグ開始通知後、終了または取り消しまでの間かどうか。
  bool _dragging = false;

  
  
  
  /// プレビュー表示前に長押しを取り消す、押下位置からの移動距離（論理ピクセル）。
  static const double _previewMoveCancelThresholdBeforeShow = 12;

  
  
  
  
  
  /// 表示済みのプレビューを閉じる移動距離（論理ピクセル）。
  ///
  /// 表示前とは別の閾値を使います。
  static const double _previewMoveHideThresholdAfterShow = 28;

  
  /// ルートのオーバーレイへ挿入した拡大表示。
  ///
  /// 未表示なら `null` です。
  OverlayEntry? _previewEntry;

  
  /// 押下したカードの拡大表示を遅延させるタイマー。
  ///
  /// 入力終了時に取り消します。
  Timer? _previewTimer;

  
  /// プレビューの開始待ちまたは表示対象として記録したカードID。
  String? _previewCardId;

  
  /// プレビューの開始を要求したポインター番号。
  ///
  /// 他のポインターの移動・解放とは区別します。
  int? _previewPointer;

  
  /// 対象ポインターを押したときの画面座標。
  ///
  /// 移動距離の基準です。
  Offset? _previewDownPos;

  
  /// プレビュー開始前に移動の取り消し条件を満たしたかどうか。
  ///
  /// 監視を終了すると偽に戻します。
  bool _previewMoved = false;

  
  /// ウィンドウのフォーカス・可視状態に対する監視を解除するための関数。
  FocusDispose? _focusDispose;

  
  /// アプリのライフサイクルと、対応環境ではウィンドウのフォーカス・可視状態を監視します。
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    
    _focusDispose = registerWindowFocusCallbacks(
      onBlurOrHidden: _cancelActiveDrag,
      onFocusOrVisible: () {
        _cancelActiveDrag();
      },
    );
  }

  
  /// 待機タイマーと拡大表示を片付け、アプリとウィンドウの監視を解除します。
  @override
  void dispose() {
    _hidePreview();

    WidgetsBinding.instance.removeObserver(this);
    _focusDispose?.call();
    super.dispose();
  }

  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _cancelActiveDrag();
    }
  }

  
  /// 拡大表示を取り消し、ドラッグ中なら対象をリセットして親に終了を通知します。
  void _cancelActiveDrag() {
    if (!mounted) return;

    _hidePreview();

    if (!_dragging) return;

    
    final id = _activeDragId;
    _dragging = false;
    _activeDragId = null;

    setState(() {
      _dragResetToken++;
    });

    if (id != null) {
      widget.onDragEnded?.call(id);
    }
  }

  
  
  
  
  /// 押下した [pointer] とカード [id] を対応付け、[downPos] を移動の基準として拡大表示を予約します。
  void _startPreviewTimer(String id, int pointer, Offset downPos) {
    _previewTimer?.cancel();

    _previewMoved = false;

    
    _previewPointer = pointer;

    
    _previewDownPos = downPos;

    
    _previewCardId = id;

    
    _previewTimer = Timer(widget.longPressDelay, () {
      if (!mounted) return;
      if (_dragging) return;
      if (_previewMoved) return;
      
      if (_previewPointer != pointer) return;
      
      if (_previewCardId != id) return;

      _showPreview(id);
    });
  }

  
  /// [id] の拡大画像をルートのオーバーレイに重ね、背後のポインター操作は遮りません。
  void _showPreview(String id) {
    if (!mounted) return;
    
    if (_previewEntry != null && _previewCardId == id) return;

    _previewEntry?.remove();
    _previewEntry = null;

    
    final overlay = Overlay.of(context, rootOverlay: true);

    _previewEntry = OverlayEntry(
      builder: (context) {
        
        final media = MediaQuery.of(context);

        
        final size = media.size;

        
        
        final maxW = (size.width * 0.55).clamp(160.0, 420.0);
        final maxH = size.height * 0.60;

        return Positioned.fill(
          child: IgnorePointer(
            child: Center(
              child: Material(
                type: MaterialType.transparency,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxW, maxHeight: maxH),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      boxShadow: [
                        BoxShadow(
                          blurRadius: 18,
                          offset: Offset(0, 10),
                          color: Color(0x55000000),
                        ),
                      ],
                    ),
                    child: CardImage(
                      cardId: id,
                      borderRadius: 0,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    overlay.insert(_previewEntry!);
  }

  
  /// 待機タイマーと拡大表示を取り除き、次のポインター入力に備えて追跡状態を解放します。
  void _hidePreview() {
    _previewTimer?.cancel();
    _previewTimer = null;
    _previewEntry?.remove();
    _previewEntry = null;
    _previewCardId = null;
    _previewPointer = null;
    _previewDownPos = null;
    _previewMoved = false;
  }

  @override
  
  Widget build(BuildContext context) {
    final n = widget.hand.length;
    if (n == 0) {
      return const SizedBox.shrink();
    }

    
    final double cardWidth = widget.cardWidth;

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < n; i++) ...[
          _cardTile(context, widget.hand[i], cardWidth),
          if (i != n - 1) SizedBox(width: widget.spacing),
        ],
      ],
    );

    
    
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: row,
    );
  }

  
  
  
  
  /// 手札の1枚に、配置状態に応じたタップ・ドラッグと共通のプレビュー操作を割り当てます。
  Widget _cardTile(BuildContext context, String id, double w) {
    
    
    final bool isPicked = widget.picked.contains(id) || !widget.enabled;

    
    final bool isSelected = widget.selectedId == id;

    Widget card = SizedBox(
      width: w,
      child: AnimatedContainer(
        
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        
        transform: Matrix4.translationValues(0, isSelected ? -3 : 0, 0),
        decoration: BoxDecoration(
          border: Border.all(
            color: isSelected ? Colors.blueAccent : Colors.transparent,
            width: 2,
          ),
          boxShadow: isSelected
              ? const [
                  BoxShadow(
                    blurRadius: 10,
                    offset: Offset(0, 6),
                    color: Color(0x33000000),
                  ),
                ]
              : null,
        ),
        child: CardImage(cardId: id, borderRadius: 0),
      ),
    );

    if (isPicked) {
      
      card = Opacity(opacity: 0.35, child: card);
    }

    
    final feedback = Material(
      type: MaterialType.transparency,
      child: SizedBox(
        width: w,
        child: CardImage(cardId: id, borderRadius: 0),
      ),
    );

    
    final interactiveChild = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: isPicked ? null : () => widget.onTap(id),
      child: card,
    );

    Widget withPreviewListener(Widget child) {
      return Listener(
        behavior: HitTestBehavior.opaque,

        
        onPointerDown: (e) {
          _startPreviewTimer(id, e.pointer, e.position);
        },

        
        onPointerMove: (e) {
          if (_previewPointer != e.pointer) return;

          
          final down = _previewDownPos;
          if (down == null) return;

          
          final delta = (e.position - down).distance;
          // 指を置いている間の微小な移動で表示が消えないよう、表示前と表示後を別の距離で判定します。
          if (_previewEntry == null) {
            
            
            if (delta >= _previewMoveCancelThresholdBeforeShow) {
              _previewMoved = true;
              _hidePreview();
            }
            return;
          }

          
          
          if (delta >= _previewMoveHideThresholdAfterShow) {
            _hidePreview();
          }
        },

        
        onPointerUp: (e) {
          if (_previewPointer == e.pointer) {
            _hidePreview();
          }
        },

        
        onPointerCancel: (e) {
          if (_previewPointer == e.pointer) {
            _hidePreview();
          }
        },
        child: child,
      );
    }

    // 配置済み・操作無効のカードにもプレビュー用のポインター監視は残します。
    if (isPicked) {
      return withPreviewListener(interactiveChild);
    }

    
    
    return withPreviewListener(
      LongPressDraggable<String>(
        
        key: ValueKey('drag-$id-$_dragResetToken'),
        data: id,
        
        
        delay: const Duration(milliseconds: 300),
        maxSimultaneousDrags: 1,
        
        dragAnchorStrategy: childDragAnchorStrategy,
        feedback: feedback,

        
        childWhenDragging: Opacity(opacity: 0.2, child: card),

        
        
        
        onDragStarted: () {
          _dragging = true;
          _activeDragId = id;
          widget.onDragStarted?.call(id);
        },

        
        onDragEnd: (_) {
          _dragging = false;
          _activeDragId = null;
          _hidePreview();
          widget.onDragEnded?.call(id);
        },

        
        onDraggableCanceled: (_, _) {
          _dragging = false;
          _activeDragId = null;
          _hidePreview();
          widget.onDragEnded?.call(id);
        },
        child: interactiveChild,
      ),
    );
  }
}
