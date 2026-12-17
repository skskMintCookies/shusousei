// ヘルプから参照する利用規約の画面。規約の本文は同梱された Markdown から取得します。
import 'package:flutter/material.dart';

import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';



/// 利用規約をアセットから非同期で読み込み、選択・スクロール可能な本文として表示します。
class TermsOfServiceDialog extends StatelessWidget {
  const TermsOfServiceDialog({super.key});

  /// 配布物に含まれる利用規約本文のアセットパス。
  static const _assetPath = 'assets/terms/terms_of_service.md';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final baseStyle = text.bodyMedium ?? const TextStyle(fontSize: 14);

    return AlertDialog(
      title: const Text('利用規約'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
        child: FutureBuilder<String>(
          future: DefaultAssetBundle.of(context).loadString(_assetPath),
          builder: (context, snapshot) {
            // 取得中は進捗表示、失敗時はエラー文を表示し、正常完了後に Markdown を描画します。
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return DefaultTextStyle.merge(
                style: baseStyle,
                child: const Text('読み込みに失敗しました。'),
              );
            }

            final data = snapshot.data ?? '';
            return SingleChildScrollView(
              child: DefaultTextStyle.merge(
                style: baseStyle,
                child: MarkdownBody(
                  data: data,
                  selectable: true,
                  styleSheet: MarkdownStyleSheet.fromTheme(
                    Theme.of(context),
                  ).copyWith(
                    p: baseStyle,
                  ),
                ),
              ),
            );
          },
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
