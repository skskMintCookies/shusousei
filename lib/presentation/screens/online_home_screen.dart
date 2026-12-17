// タイトルから近距離対戦に入るための入力画面です。通信は役割を選んだ後の画面で開始します。


import 'package:flutter/material.dart';

import '../widgets/glass_panel.dart';
import '../widgets/table_background.dart';
import 'online_nearby_matchmaking_screen.dart';

/// 表示名と合言葉を受け取り、ホストまたは参加者として [OnlineNearbyMatchmakingScreen] を開く画面です。
class OnlineHomeScreen extends StatefulWidget {
  /// 役割をまだ選んでいない合言葉入力画面を作成します。
  const OnlineHomeScreen({super.key});

  @override
  State<OnlineHomeScreen> createState() => _OnlineHomeScreenState();
}

/// 入力欄と、合言葉の検証結果を表示し始めるタイミングを管理します。
class _OnlineHomeScreenState extends State<OnlineHomeScreen> {
  /// 相手に通知する名前の入力欄です。
  ///
  /// 空白だけの場合も開始時に `Player` を用います。
  final _nameCtrl = TextEditingController(text: 'Player');
  /// 両端末が同じサービスと対戦待ちを指定するための合言葉の入力欄です。
  final _passCtrl = TextEditingController();

  /// 合言葉の初回編集または開始操作の後に、検証結果を表示するためのフラグです。
  bool _touched = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  /// [raw] の前後の空白を除き、空または UTF-16 で 10 コード単位を超えると説明を返します。
  ///
  /// 条件を満たす場合は `null` を返します。
  String? _passphraseErrorText(String raw) {
    final v = raw.trim();
    if (v.isEmpty) return '合言葉を入力してください。';
    if (v.length > 10) return '最大10文字です。';
    return null;
  }

  /// 入力を検証し、合言葉と表示名を [role] に対応する接続画面へ渡します。
  ///
  /// この画面はナビゲーターに残し、対戦終了後の戻り先にします。
  void _start(OnlineNearbyRole role) {
    if (!_touched) {
      setState(() => _touched = true);
    }

    final name = _nameCtrl.text.trim();
    final pass = _passCtrl.text.trim();

    final err = _passphraseErrorText(pass);
    if (err != null) {
      setState(() {});
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OnlineNearbyMatchmakingScreen(
          role: role,
          name: name.isEmpty ? 'Player' : name,
          passphrase: pass,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('オンライン')),
      body: Stack(
        children: [
          const Positioned.fill(child: TableBackground(seed: 7)),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                GlassPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('対戦相手を探す', style: text.titleLarge),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: '名前',
                          prefixIcon: Icon(Icons.person_rounded),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _passCtrl,
                        maxLength: 10,
                        onChanged: (_) {
                          if (!_touched) {
                            setState(() => _touched = true);
                          } else {
                            setState(() {});
                          }
                        },
                        decoration: InputDecoration(
                          labelText: '合言葉（最大10文字）',
                          counterText: '',
                          prefixIcon: const Icon(Icons.key_rounded),
                          errorText: _touched ? _passphraseErrorText(_passCtrl.text) : null,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => _start(OnlineNearbyRole.host),
                              icon: const Icon(Icons.wifi_tethering_rounded),
                              label: const Text('ホスト'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => _start(OnlineNearbyRole.client),
                              icon: const Icon(Icons.search_rounded),
                              label: const Text('参加'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '※同じ合言葉同士がマッチングします',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65),
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
