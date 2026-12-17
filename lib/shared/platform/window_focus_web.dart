// ブラウザーでウィンドウのフォーカスと文書の表示状態を監視し、プレビューの終了などを通知します。


import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// この登録で追加した DOM のイベントリスナーを取り除く関数です。
typedef FocusDispose = void Function();









/// ウィンドウのフォーカスと文書の可視性を購読し、それらをまとめて解除する関数を返します。
///
/// `blur` または文書の非表示で [onBlurOrHidden] を、`focus` または文書の再表示で任意の [onFocusOrVisible] を呼びます。イベント間の重複は排除しません。
FocusDispose registerWindowFocusCallbacks({
  required void Function() onBlurOrHidden,
  void Function()? onFocusOrVisible,
}) {
  final JSFunction onBlur = ((JSObject _) {
    onBlurOrHidden();
  }).toJS;

  final JSFunction onFocus = ((JSObject _) {
    onFocusOrVisible?.call();
  }).toJS;

  final JSFunction onVisibilityChange = ((JSObject _) {
    final hidden = web.document.hidden;
    if (hidden == true) {
      onBlurOrHidden();
    } else {
      onFocusOrVisible?.call();
    }
  }).toJS;

  web.window.addEventListener('blur', onBlur);
  web.window.addEventListener('focus', onFocus);
  web.document.addEventListener('visibilitychange', onVisibilityChange);

  // DOM に登録したときと同一の JavaScript 関数を指定して、三つのリスナーを解除します。
  return () {
    web.window.removeEventListener('blur', onBlur);
    web.window.removeEventListener('focus', onFocus);
    web.document.removeEventListener('visibilitychange', onVisibilityChange);
  };
}
