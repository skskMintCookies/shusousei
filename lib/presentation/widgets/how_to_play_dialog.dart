// ヘルプで選ぶ遊び方の文書画面。アセットの Markdown を読み、本文中の画像URLを表示方法に応じて解決します。
import 'package:flutter/material.dart';

import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

/// 遊び方の Markdown をアセットから非同期で読み込み、選択・スクロール可能な本文として表示します。
class HowToPlayDialog extends StatelessWidget {
  const HowToPlayDialog({super.key});

  /// 遊び方の本文を格納するアセットパス。
  static const _assetPath = 'assets/howtoplay/how_to_play.md';
  /// 本文から相対パスで参照する画像の基準ディレクトリ。
  static const _assetBaseDir = 'assets/howtoplay/';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final baseStyle = text.bodyMedium ?? const TextStyle(fontSize: 14);

    return AlertDialog(
      title: const Text('遊び方'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
        child: FutureBuilder<String>(
          future: DefaultAssetBundle.of(context).loadString(_assetPath),
          builder: (context, snapshot) {
            // 読み込み中は進捗表示、取得時のエラーは失敗表示、正常完了後は本文を表示します。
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
                  imageBuilder: (uri, title, alt) => _buildImage(uri),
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

  /// [uri] の HTTP(S) 画像、`resource:` のアセット、文書相対の画像を描き分けます。
  ///
  /// `w` と `h` は任意の表示寸法で、対応しないスキームでは画像領域を表示しません。
  static Widget _buildImage(Uri uri) {
    final width = _parseDimension(uri.queryParameters['w']);
    final height = _parseDimension(uri.queryParameters['h']);

    final raw = uri.toString();

    if (uri.scheme == 'http' || uri.scheme == 'https') {
      return Image.network(raw, width: width, height: height, fit: BoxFit.contain);
    }

    if (uri.scheme == 'resource') {
      final path = _trimLeadingSlash(uri.path);
      return Image.asset(path, width: width, height: height, fit: BoxFit.contain);
    }

    if (uri.scheme.isEmpty) {
      final path = _trimLeadingSlash(uri.path);
      return Image.asset(
        '$_assetBaseDir$path',
        width: width,
        height: height,
        fit: BoxFit.contain,
      );
    }

    return const SizedBox.shrink();
  }

  /// アセットパスにするために [path] の先頭にあるスラッシュを1つだけ除きます。
  static String _trimLeadingSlash(String path) {
    if (path.startsWith('/')) return path.substring(1);
    return path;
  }

  /// 画像寸法の指定値を数値化し、未指定・数値化不能・0以下なら `null` を返します。
  static double? _parseDimension(String? value) {
    if (value == null) return null;
    final v = double.tryParse(value);
    if (v == null) return null;
    if (v <= 0) return null;
    return v;
  }
}
