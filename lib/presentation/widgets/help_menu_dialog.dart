// ヘルプ項目をコールバックで開くダイアログ部品。タイトル画面が使うボトムシート形式のメニューとは別の入口です。
import 'package:flutter/material.dart';



/// 遊び方・利用規約・プライバシーポリシーの表示処理を呼び出し元から受け取るメニュー。
///
/// 項目を選ぶと自分のダイアログを先に閉じてから、該当する非同期処理を待ちます。
class HelpMenuDialog extends StatelessWidget {
  /// 遊び方を選んだ後に呼ぶ表示処理。
  final Future<void> Function() onHowToPlay;
  /// 利用規約を選んだ後に呼ぶ表示処理。
  final Future<void> Function() onTermsOfService;
  /// プライバシーポリシーを選んだ後に呼ぶ表示処理。
  final Future<void> Function() onPrivacyPolicy;

  /// 選択先ごとに、ダイアログを閉じた後に実行する処理を指定します。
  const HelpMenuDialog({
    super.key,
    required this.onHowToPlay,
    required this.onTermsOfService,
    required this.onPrivacyPolicy,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('ヘルプ'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              onPressed: () async {
                Navigator.of(context).pop();
                await onHowToPlay();
              },
              icon: const Icon(Icons.help_outline_rounded),
              label: const Text('遊び方'),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () async {
                Navigator.of(context).pop();
                await onTermsOfService();
              },
              icon: const Icon(Icons.description_rounded),
              label: const Text('利用規約'),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () async {
                Navigator.of(context).pop();
                await onPrivacyPolicy();
              },
              icon: const Icon(Icons.privacy_tip_rounded),
              label: const Text('プライバシーポリシー'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('閉じる'),
        ),
      ],
    );
  }
}
