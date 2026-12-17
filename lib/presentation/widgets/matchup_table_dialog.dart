// 設定シートから開く相性表。ルール計算を行うのではなく、同梱された一覧画像を表示します。
import 'package:flutter/material.dart';





/// 相性表の画像をパン・拡大操作の対象として表示するダイアログ。
class MatchupTableDialog extends StatelessWidget {
  const MatchupTableDialog({super.key});

  /// 相性表として表示する画像のアセットパス。
  static const String _assetPath = 'assets/images/ui/matchup_matrix.webp';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('相性表'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(
          
          maxWidth: 700,
          maxHeight: 700,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          // 画像の縦横比を保ったまま、等倍から4倍までの拡大と移動を許可します。
          child: InteractiveViewer(
            minScale: 1.0,
            maxScale: 4.0,
            child: Image.asset(
              _assetPath,
              fit: BoxFit.contain,
              
              // 読み込みに失敗した場合は白紙の代わりに対象のアセットパスを表示します。
              errorBuilder: (context, error, stackTrace) {
                return Center(
                  child: Text(
                    '相性表画像を読み込めませんでした。\n$_assetPath',
                    textAlign: TextAlign.center,
                  ),
                );
              },
            ),
          ),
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
