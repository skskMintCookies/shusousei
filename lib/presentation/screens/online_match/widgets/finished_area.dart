// 対戦終了時に手札の代わりに表示する操作領域。勝者・終了理由を表示し、次の画面への移動をコントローラーへ委ねます。


import 'package:flutter/material.dart';

import '../../online_match_controller.dart';

/// 自分の席から見た試合結果と、コントローラーに退出を求めるボタンを表示します。
class FinishedArea extends StatelessWidget {
  /// 自分の席の判定と、終了画面を離れる操作の受け渡し先。
  final OnlineMatchController controller;
  /// 受信状態の勝者の席。
  ///
  /// `null` は引き分け、自分と異なる席は敗北として表示します。
  final dynamic winner;
  
  /// 「次へ」を操作できるかどうか。
  ///
  /// 偽の間はボタンを無効にして演出中と表示します。
  final bool interactionsEnabled;
  /// 親から渡される自分の再戦希望の有無。
  ///
  /// この領域の表示やボタンの条件には使いません。
  final bool myRequested;
  /// 親から渡される相手の再戦希望の有無。
  ///
  /// この領域では参照しません。
  final bool oppRequested;
  /// 親から渡される試合数の上限。
  ///
  /// 未取得なら `null` で、この領域では参照しません。
  final int? maxMatches;
  /// サーバーから通知された終了理由の文字列（理由コードまたは日本語の理由文）。
  ///
  /// `null` のときは理由欄を表示しません。
  final String? gameOverReason;

  /// 試合結果と操作の有効状態を受け取ります。
  const FinishedArea({
    super.key,
    required this.controller,
    required this.winner,
    required this.interactionsEnabled,
    required this.myRequested,
    required this.oppRequested,
    required this.maxMatches,
    required this.gameOverReason,
  });

  /// 既知の理由コードを日本語に変換し、それ以外の [reason] は「終了理由: 」に続けてそのまま表示します。
  String _reasonText(String? reason) {
    switch (reason) {
      case 'timeout_forfeit':
        return '棄権敗北（タイムアウト2回連続）';
      case 'disconnect_loss':
        return '切断敗北';
      case 'manual_forfeit':
      case 'forfeit':
        return '降参';
      case 'series_time_cap':
      case 'match_time_cap':
        return '時間上限により終了';
      default:
        return '終了理由: ${reason ?? ""}';
    }
  }

  /// [winner] と自分の席を照合し、勝利・敗北・引き分けの表示を選びます。
  String _winnerText() {
    if (winner == null) return '引き分け';
    if (winner == controller.seat) return '勝利';
    return '敗北';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '結果: ${_winnerText()}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        if (!interactionsEnabled) ...[
          const SizedBox(height: 6),
          Text(
            '演出を再生中...',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ],
        if (gameOverReason != null) ...[
          Text(
            _reasonText(gameOverReason),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
        
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: interactionsEnabled ? controller.exitToPassphraseInput : null,
          icon: const Icon(Icons.arrow_forward_rounded),
          label: const Text('次へ'),
        ),
      ],
    );
  }
}
