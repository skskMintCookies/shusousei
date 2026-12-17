// ルートで生成した音量設定を画面ツリーに公開し、設定画面から同じインスタンスを参照できるようにします。


import 'package:flutter/widgets.dart';
import 'settings_controller.dart';


/// 配下のウィジェットへ [SettingsController] とその変更通知を届けるスコープです。
class SettingsScope extends InheritedNotifier<SettingsController> {
  
  /// 設定を保有する [controller] を、子のウィジェットツリーに公開します。
  const SettingsScope({
    super.key,
    required SettingsController controller,
    required super.child,
  }) : super(notifier: controller);

  
  /// [context] から最も近い設定を取得し、その変更への依存を登録します。
  ///
  /// 祖先に [SettingsScope] が必要です。見つからない場合に既定の設定を生成する処理はありません。
  static SettingsController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SettingsScope>();
    assert(scope != null, 'SettingsScope が見つかりません。main.dart でラップしてください。');
    return scope!.notifier!;
  }
}
