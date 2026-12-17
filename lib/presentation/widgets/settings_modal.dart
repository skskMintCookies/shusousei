// タイトル画面と対戦画面で共用する設定シート。共有のBGM音量、相性表の参照と、対戦中の降参操作を扱います。
import 'package:flutter/material.dart';

import '../../shared/settings/settings_scope.dart';
import 'matchup_table_dialog.dart';

/// [context] に設定シートを開き、シートが閉じるまで待ちます。
///
/// 音量は [SettingsScope] のコントローラーに0から1の値を渡します。
/// [onForfeit] がなければ降参項目を表示しません。指定時は [forfeitEnabled] が真で、
/// 確認も実行も進行中でない場合にだけ降参を受け付けます。確認後は処理の結果が真のときだけシートを閉じます。
Future<void> showSettingsModal(
  BuildContext context, {
  Future<bool> Function()? onForfeit,
  bool forfeitEnabled = true,
}) async {
  final settings = SettingsScope.of(context);

  await showModalBottomSheet<void>(
    context: context,

    showDragHandle: true,

    isScrollControlled: true,
    builder: (ctx) {
      // 確認ダイアログの表示中と確認後の要求待ちを分け、どちらの間も重ねて降参操作を開始させません。
      bool forfeitInFlight = false;

      bool forfeitDialogOpen = false;
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: 16 + MediaQuery.of(ctx).viewInsets.bottom,
          ),

          child: StatefulBuilder(
            builder: (context, setState) {
              return AnimatedBuilder(
                animation: settings,
                builder: (context, _) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              '設定',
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

                      const Text('BGM音量'),
                      Row(
                        children: [
                          const Icon(Icons.volume_off),
                          Expanded(
                            child: Slider(
                              value: settings.bgmVolume,
                              min: 0,
                              max: 1,
                              divisions: 20,
                              label: '${(settings.bgmVolume * 100).round()}%',
                              onChanged: (v) => settings.setBgmVolume(v),
                            ),
                          ),
                          const Icon(Icons.volume_up),
                        ],
                      ),

                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.grid_on),
                        title: const Text('相性表を確認'),
                        subtitle: const Text('いつでも確認できます'),

                        onTap: () async {
                          await showDialog<void>(
                            context: ctx,
                            builder: (_) => const MatchupTableDialog(),
                          );
                        },
                      ),

                      if (onForfeit != null) ...[
                        const SizedBox(height: 8),
                        const Divider(),
                        const SizedBox(height: 8),
                        Text(
                          '対戦',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withValues(alpha: 0.7),
                          ),
                        ),
                        const SizedBox(height: 6),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.flag_rounded),
                          title: const Text('降参'),
                          subtitle: const Text('この試合は敗北として終了します'),
                          enabled:
                              forfeitEnabled &&
                              !forfeitInFlight &&
                              !forfeitDialogOpen,
                          onTap: () async {
                            if (!forfeitEnabled ||
                                forfeitInFlight ||
                                forfeitDialogOpen)
                              return;

                            setState(() {
                              forfeitDialogOpen = true;
                            });

                            bool? confirmed;
                            try {
                              confirmed = await showDialog<bool>(
                                context: ctx,
                                barrierDismissible: false,
                                builder: (dialogCtx) {
                                  return AlertDialog(
                                    title: const Text('降参しますか？'),
                                    content: const Text(
                                      '降参するとこの試合は敗北として終了します。取り消しできません。',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(dialogCtx).pop(false),
                                        child: const Text('キャンセル'),
                                      ),
                                      FilledButton(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: Theme.of(
                                            dialogCtx,
                                          ).colorScheme.error,
                                          foregroundColor: Theme.of(
                                            dialogCtx,
                                          ).colorScheme.onError,
                                        ),
                                        onPressed: () =>
                                            Navigator.of(dialogCtx).pop(true),
                                        child: const Text('降参する'),
                                      ),
                                    ],
                                  );
                                },
                              );
                            } finally {
                              if (ctx.mounted) {
                                setState(() {
                                  forfeitDialogOpen = false;
                                });
                              }
                            }

                            if (confirmed != true) return;

                            setState(() {
                              forfeitInFlight = true;
                            });

                            // コールバックが失敗しても実行中の表示は解除します。偽を返した場合、この経路ではシートを閉じません。
                            bool ok = false;
                            try {
                              ok = await onForfeit();
                            } finally {
                              if (ctx.mounted) {
                                setState(() {
                                  forfeitInFlight = false;
                                });
                              }
                            }

                            if (!ctx.mounted) return;

                            if (ok) {
                              Navigator.of(ctx).pop();
                              // ScaffoldMessenger.of(ctx).showSnackBar(
                              //   const SnackBar(content: Text('降参を送信しました')),
                              // );
                            }
                          },
                          trailing: forfeitInFlight
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.chevron_right),
                        ),
                      ],
                    ],
                  );
                },
              );
            },
          ),
        ),
      );
    },
  );
}
