// ブラウザー用イベントを使用しない環境の実装です。共通の呼び出し元に同じ解除インターフェースを提供します。


/// イベントを登録しない環境でも呼び出せる解除関数です。
typedef FocusDispose = void Function();


/// どちらのコールバックも登録せず、何も行わない解除関数を返します。
FocusDispose registerWindowFocusCallbacks({
  required void Function() onBlurOrHidden,
  void Function()? onFocusOrVisible,
}) {
  
  return () {};
}
