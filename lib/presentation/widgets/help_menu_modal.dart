// タイトル画面のヘルプ入口。ボトムシートで選んだ項目を、対応する文書ダイアログへ振り分けます。
import 'package:flutter/material.dart';

import 'how_to_play_dialog.dart';
import 'privacy_policy_dialog.dart';
import 'terms_of_service_dialog.dart';

/// シートを閉じるときの選択結果。
///
/// 選ばずに閉じる場合は値を返しません。
enum _HelpMenuAction { howToPlay, termsOfService, privacyPolicy }

/// [context] 上にヘルプの選択肢を表示し、シートが閉じた後に選択された文書を開きます。
///
/// 選択なし、または待機中に元の画面が外れた場合は文書を開きません。
/// 文書を開いた場合は、そのダイアログが閉じたときに完了します。
Future<void> showHelpMenuModal(BuildContext context) async {
  final action = await showModalBottomSheet<_HelpMenuAction>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: 16 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'ヘルプ',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close),
                    tooltip: '閉じる',
                  ),
                ],
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.help_outline_rounded),
                title: const Text('遊び方'),
                subtitle: const Text('ルールと操作方法を確認します'),
                onTap: () => Navigator.of(ctx).pop(_HelpMenuAction.howToPlay),
                trailing: const Icon(Icons.chevron_right),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.description_rounded),
                title: const Text('利用規約'),
                onTap: () =>
                    Navigator.of(ctx).pop(_HelpMenuAction.termsOfService),
                trailing: const Icon(Icons.chevron_right),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.privacy_tip_rounded),
                title: const Text('プライバシーポリシー'),
                onTap: () =>
                    Navigator.of(ctx).pop(_HelpMenuAction.privacyPolicy),
                trailing: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
      );
    },
  );

  if (!context.mounted || action == null) return;

  switch (action) {
    case _HelpMenuAction.howToPlay:
      await showDialog<void>(
        context: context,
        builder: (_) => const HowToPlayDialog(),
      );
      return;
    case _HelpMenuAction.termsOfService:
      await showDialog<void>(
        context: context,
        builder: (_) => const TermsOfServiceDialog(),
      );
      return;
    case _HelpMenuAction.privacyPolicy:
      await showDialog<void>(
        context: context,
        builder: (_) => const PrivacyPolicyDialog(),
      );
      return;
  }
}
