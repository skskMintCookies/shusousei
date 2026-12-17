// 捨て札などの画像に長押しプレビューを付ける部品。公開範囲を保ったまま、元の表示とは別に拡大画像を重ねます。


import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'card_image.dart';


/// 子へのタップと長押しを区別し、長押しの間だけカード画像をルートのオーバーレイに表示します。
class HoldToPreviewCard extends StatefulWidget {
  
  /// 拡大するカードのID。
  ///
  /// `null` または空文字列なら裏面を使用します。
  final String? cardId;

  
  
  /// 元のカードが裏向きかどうか。
  ///
  /// 真の場合は [cardId] があっても表面を読み出しません。
  final bool faceDown;

  
  /// タップと長押しを区別するため、長押し認識器に渡す待ち時間。
  final Duration longPressDelay;

  
  /// 通常のタップを通知する処理。
  ///
  /// 未指定でもプレビューは利用できます。
  final VoidCallback? onTap;

  
  /// 元のサイズで表示し、ジェスチャーの対象にする部品。
  final Widget child;

  
  
  /// 長押しで拡大するかどうか。
  ///
  /// 偽のときはタップだけを扱います。
  final bool enablePreview;

  /// 元の表示に、同じカードIDと向きのプレビューを結び付けます。
  const HoldToPreviewCard({
    super.key,
    required this.child,
    required this.cardId,
    this.faceDown = false,
    this.longPressDelay = const Duration(milliseconds: 180),
    this.onTap,
    this.enablePreview = true,
  });

  @override
  State<HoldToPreviewCard> createState() => _HoldToPreviewCardState();
}

/// プレビューの表示中だけオーバーレイの項目を保持するライフサイクル監視状態。
class _HoldToPreviewCardState extends State<HoldToPreviewCard>
    with WidgetsBindingObserver {
  
  /// 表示中の拡大画像。
  ///
  /// `null` は未表示を示し、重複挿入を避ける判定にも使います。
  OverlayEntry? _previewEntry;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  /// 拡大表示を除去してからアプリの状態監視を解除します。
  @override
  void dispose() {
    _hidePreview();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// アプリが再開状態から外れた際には、ポインター解放を待たずにプレビューを閉じます。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _hidePreview();
    }
  }

  /// 長押し成立時に拡大表示を追加し、裏向き指定・ID未取得・空のIDでは裏面を維持します。
  void _showPreview() {
    if (!mounted) return;
    if (!widget.enablePreview) return;
    if (_previewEntry != null) return;

    final overlay = Overlay.of(context, rootOverlay: true);

    _previewEntry = OverlayEntry(
      builder: (context) {
        final media = MediaQuery.of(context);
        final size = media.size;

        
        
        final maxW = (size.width * 0.55).clamp(160.0, 420.0);
        final maxH = size.height * 0.60;

        final showBack =
            widget.faceDown || widget.cardId == null || widget.cardId!.isEmpty;

        return Positioned.fill(
          child: IgnorePointer(
            child: Center(
              child: Material(
                type: MaterialType.transparency,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxW, maxHeight: maxH),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: const [
                      BoxShadow(
                        blurRadius: 18,
                        offset: Offset(0, 10),
                        color: Color(0x55000000),
                      ),
                    ],
                    ),
                    child: CardImage(
                      cardId: showBack ? null : widget.cardId,
                      faceDown: showBack,
                      borderRadius: 18,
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

  /// 長押し終了・取り消し・画面離脱の際に、表示中の項目を取り除きます。
  void _hidePreview() {
    _previewEntry?.remove();
    _previewEntry = null;
  }

  @override
  Widget build(BuildContext context) {
    
    if (!widget.enablePreview) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: widget.child,
      );
    }

    
    
    
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              () => TapGestureRecognizer(),
              (instance) {
                instance.onTap = widget.onTap;
              },
            ),
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(duration: widget.longPressDelay),
              (instance) {
                instance.onLongPressStart = (_) {
                  _showPreview();
                };
                instance.onLongPressEnd = (_) {
                  _hidePreview();
                };
                instance.onLongPressCancel = () {
                  _hidePreview();
                };
              },
            ),
      },
      child: widget.child,
    );
  }
}
