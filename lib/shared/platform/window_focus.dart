// 手札の長押しプレビューが使うフォーカス通知の入口です。条件付き import でブラウザーとそれ以外の実装を切り替えます。


import 'window_focus_stub.dart'
    if (dart.library.js_interop) 'window_focus_web.dart'
    as impl;


/// 登録したイベントリスナーを解除するため、登録元が保持する関数です。
typedef FocusDispose = void Function();



/// フォーカス喪失または非表示を [onBlurOrHidden] に、復帰を [onFocusOrVisible] に通知する処理を登録します。
///
/// `dart.library.js_interop` が有効ならブラウザーのイベントを購読し、それ以外では通知しません。戻り値は登録の解除に使います。
FocusDispose registerWindowFocusCallbacks({
  required void Function() onBlurOrHidden,
  void Function()? onFocusOrVisible,
}) {
  return impl.registerWindowFocusCallbacks(
    onBlurOrHidden: onBlurOrHidden,
    onFocusOrVisible: onFocusOrVisible,
  );
}
