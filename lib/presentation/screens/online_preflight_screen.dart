// タイトルから開く近距離対戦の事前確認画面です。通信には接続せず、Android の権限と端末設定を表示します。
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../widgets/glass_panel.dart';
import '../widgets/table_background.dart';

/// 近距離通信で使用する権限とサービスを確認し、権限要求や端末設定を開く画面です。
class OnlinePreflightScreen extends StatefulWidget {
  /// 対戦ルームに参加せず、現在の端末の状態を確認します。
  const OnlinePreflightScreen({super.key});

  @override
  State<OnlinePreflightScreen> createState() => _OnlinePreflightScreenState();
}

/// ライフサイクルの再開を監視し、OS の状態を操作付きの表示行へ変換します。
class _OnlinePreflightScreenState extends State<OnlinePreflightScreen>
    with WidgetsBindingObserver {
  /// Android の `MainActivity` と権限の設定可否、Bluetooth の状態、設定画面の起動をやり取りするチャネルです。
  static const MethodChannel _settingsChannel = MethodChannel(
    'shusousei/system_settings',
  );

  /// 最後に取得した Android API レベルです。
  ///
  /// 非 Android では `null` となり、現在の画面には表示しません。
  int? _sdkInt;
  /// 状態の取得中で、結果一覧の代わりに進行表示を出すかどうかを示します。
  bool _loading = true;
  /// 前回の照会から組み立てた権限・端末設定・案内の表示行です。
  List<_RowModel> _rows = const [];

  /// アプリの状態監視を登録し、最初の端末状態を照会します。
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  /// この画面を離れるときにライフサイクルの監視を解除します。
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 端末設定などからアプリが再開されたら、表示行を作り直します。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    }
  }

  /// Android 側で [androidPermissionName] が実行時に設定する権限に該当するかを照会します。
  ///
  /// すでに許可されたかを調べる操作ではありません。応答が `true` 以外の場合と、呼び出しに失敗した場合は `false` を返します。
  Future<bool> _isPermissionConfigurable(String androidPermissionName) async {
    try {
      final configurable = await _settingsChannel.invokeMethod<bool>(
        'isPermissionConfigurable',
        {'permission': androidPermissionName},
      );
      return configurable == true;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// 現在の OS に合わせて一覧を再取得し、全行がそろってから画面に反映します。
  ///
  /// Web と Android 以外では対象外の案内だけを表示します。Android では Bluetooth 権限のほか、
  /// 端末側が設定対象と答えた位置情報・近くの Wi-Fi の権限を調べ、続いて端末サービスを照会します。
  Future<void> _refresh() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      setState(() {
        _sdkInt = null;
        _rows = const [
          _RowModel(
            title: 'この機能はAndroid端末のみ対象です',
            statusText: '対象外',
            kind: _RowKind.info,
            section: _RowSection.info,
          ),
        ];
        _loading = false;
      });
      return;
    }

    setState(() => _loading = true);

    final info = await DeviceInfoPlugin().androidInfo;
    final sdk = info.version.sdkInt;

    final rows = <_RowModel>[];

    rows.add(await _bluetoothPermissionRow(sdk: sdk));

    final locationPermissionConfigurable = await _isPermissionConfigurable(
      'android.permission.ACCESS_FINE_LOCATION',
    );
    if (locationPermissionConfigurable) {
      rows.add(await _locationPermissionRow());
    }

    final nearbyWifiPermissionConfigurable = await _isPermissionConfigurable(
      'android.permission.NEARBY_WIFI_DEVICES',
    );
    if (nearbyWifiPermissionConfigurable) {
      rows.add(await _nearbyWifiPermissionRow());
    }

    rows.add(await _bluetoothServiceRow(sdk: sdk));
    rows.add(await _locationServiceRow());

    setState(() {
      _sdkInt = sdk;
      _rows = rows;
      _loading = false;
    });
  }

  /// [sdk] が 31 未満なら個別照会せず OK とし、それ以外はスキャン・接続・広告の権限をまとめて判定します。
  Future<_RowModel> _bluetoothPermissionRow({required int sdk}) async {
    if (sdk < 31) {
      return const _RowModel(
        title: 'Bluetooth権限',
        statusText: 'OK',
        kind: _RowKind.ok,
        section: _RowSection.permissions,
      );
    }

    final perms = <Permission>[
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.bluetoothAdvertise,
    ];
    return _permissionRow(
      title: 'Bluetooth権限',
      perms: perms,
      section: _RowSection.permissions,
    );
  }

  /// 近くの Wi-Fi デバイス権限を、許可状態に対応する操作付きの行にします。
  Future<_RowModel> _nearbyWifiPermissionRow() async {
    return _permissionRow(
      title: '近くのWi-Fiデバイス権限',
      perms: const [Permission.nearbyWifiDevices],
      section: _RowSection.permissions,
    );
  }

  /// 位置情報サービスの有効状態とは独立に、位置情報権限の許可状態を行にします。
  Future<_RowModel> _locationPermissionRow() async {
    return _permissionRow(
      title: '位置情報権限',
      perms: const [Permission.location],
      section: _RowSection.permissions,
    );
  }

  /// [perms] のすべてが許可済みなら操作なしの行、それ以外なら対応操作を持つ行を返します。
  ///
  /// 恒久的に拒否された項目が一つでもあればアプリ設定を開き、それ以外は権限を要求します。
  /// 操作の呼び出しが完了すると表示を再取得します。
  Future<_RowModel> _permissionRow({
    required String title,
    required List<Permission> perms,
    required _RowSection section,
  }) async {
    final statuses = await Future.wait(perms.map((p) => p.status));
    final granted = statuses.every((s) => s.isGranted);
    final permanentlyDenied = statuses.any((s) => s.isPermanentlyDenied);

    if (granted) {
      return _RowModel(
        title: title,
        statusText: 'OK',
        kind: _RowKind.ok,
        section: section,
      );
    }

    if (permanentlyDenied) {
      return _RowModel(
        title: title,
        statusText: '未許可',
        kind: _RowKind.required,
        section: section,
        actionKind: _ActionKind.settings,
        action: () async {
          await openAppSettings();
          await _refresh();
        },
      );
    }

    return _RowModel(
      title: title,
      statusText: '未許可',
      kind: _RowKind.required,
      section: section,
      actionKind: _ActionKind.allow,
      action: () async {
        await perms.request();
        await _refresh();
      },
    );
  }

  /// 位置情報サービスの ON/OFF を表示し、OFF の行からは端末の位置情報設定を開きます。
  Future<_RowModel> _locationServiceRow() async {
    final enabled = (await Permission.location.serviceStatus).isEnabled;
    return _RowModel(
      title: '位置情報',
      statusText: enabled ? 'ON' : 'OFF',
      kind: enabled ? _RowKind.ok : _RowKind.required,
      section: _RowSection.deviceSettings,
      actionKind: enabled ? null : _ActionKind.settings,
      action: enabled
          ? null
          : () async {
              await _settingsChannel.invokeMethod('openLocationSettings');
              await _refresh();
            },
    );
  }

  /// Android チャネルの応答が `true` なら Bluetooth を ON とし、それ以外は設定画面への操作を表示します。
  Future<_RowModel> _bluetoothServiceRow({required int sdk}) async {
    final enabled = await _settingsChannel.invokeMethod<bool>(
      'isBluetoothEnabled',
    );
    final isOn = enabled == true;
    return _RowModel(
      title: 'Bluetooth',
      statusText: isOn ? 'ON' : 'OFF',
      kind: isOn ? _RowKind.ok : _RowKind.required,
      section: _RowSection.deviceSettings,
      actionKind: isOn ? null : _ActionKind.settings,
      action: isOn
          ? null
          : () async {
              await _settingsChannel.invokeMethod('openBluetoothSettings');
              await _refresh();
            },
    );
  }

  /// 要対応と分類した全行の状態が OK または ON かを判定します。
  ///
  /// そのような行がない場合は、初期の空一覧も含めて `true` を返します。
  bool get _allOk {
    final requiredRows = _rows.where((r) => r.kind == _RowKind.required);
    return requiredRows.every(
      (r) => r.statusText == 'OK' || r.statusText == 'ON',
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final permissionRows = _rows
        .where((r) => r.section == _RowSection.permissions)
        .toList(growable: false);
    final deviceSettingRows = _rows
        .where((r) => r.section == _RowSection.deviceSettings)
        .toList(growable: false);
    final infoRows = _rows
        .where((r) => r.section == _RowSection.info)
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('対戦準備(権限確認)'),
        actions: [
          IconButton(
            tooltip: '再チェック',
            onPressed: _loading ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: TableBackground(seed: 11)),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                GlassPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // if (_sdkInt != null)
                      //   Text('Android SDK: $_sdkInt', style: text.bodySmall),
                      // const SizedBox(height: 8),
                      if (_loading)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (infoRows.isNotEmpty)
                        ...infoRows.map(_RowTile.new)
                      else ...[
                        if (permissionRows.isNotEmpty) ...[
                          Text('権限', style: text.titleMedium),
                          const SizedBox(height: 8),
                          ...permissionRows.map(_RowTile.new),
                          const SizedBox(height: 14),
                        ],
                        if (deviceSettingRows.isNotEmpty) ...[
                          Text('端末設定', style: text.titleMedium),
                          const SizedBox(height: 8),
                          ...deviceSettingRows.map(_RowTile.new),
                        ],
                      ],
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _allOk
                            ? () => Navigator.of(context).pop()
                            : null,
                        child: const Text('完了'),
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

/// 行の状態をアイコンに変換し、必要なときだけ許可要求または設定画面へのボタンを表示します。
class _RowTile extends StatelessWidget {
  final _RowModel model;

  const _RowTile(this.model, {super.key});

  @override
  Widget build(BuildContext context) {
    IconData icon;
    switch (model.kind) {
      case _RowKind.ok:
        icon = Icons.check_circle_rounded;
        break;
      case _RowKind.na:
        icon = Icons.do_not_disturb_on_rounded;
        break;
      case _RowKind.info:
        icon = Icons.info_rounded;
        break;
      case _RowKind.required:
        icon = Icons.error_rounded;
        break;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon),
        title: Text(model.title),
        subtitle: Text(model.statusText),
        trailing: model.actionKind == null
            ? null
            : (model.actionKind == _ActionKind.allow
                  ? FilledButton(
                      onPressed: model.action,
                      child: const Text('許可する'),
                    )
                  : OutlinedButton(
                      onPressed: model.action,
                      child: const Text('設定を開く'),
                    )),
      ),
    );
  }
}

/// 状態アイコンの分類です。
///
/// `required` は完了ボタンの判定対象となります。
enum _RowKind { ok, required, na, info }

/// その場で権限を要求する操作と、OS の設定画面に移る操作の区別です。
enum _ActionKind { allow, settings }

/// 権限、端末設定、または対象外などの案内を分ける表示区分です。
enum _RowSection { permissions, deviceSettings, info }

/// 状態照会の結果と、その状態を変更する操作を一行にまとめた値です。
class _RowModel {
  /// 権限またはサービスなど、確認対象を示すラベルです。
  final String title;
  /// 許可状況または ON/OFF など、行に表示する状態です。
  final String statusText;
  /// 状態アイコンと画面の完了条件に使う分類です。
  final _RowKind kind;
  /// 画面内でこの行を並べる区分です。
  final _RowSection section;
  /// ボタンの種類です。
  ///
  /// `null` の行には操作ボタンを表示しません。
  final _ActionKind? actionKind;
  /// ボタンが実行する権限要求または設定画面起動の非同期処理です。
  ///
  /// 操作を伴わない行は `null` です。
  final Future<void> Function()? action;

  const _RowModel({
    required this.title,
    required this.statusText,
    required this.kind,
    required this.section,
    this.actionKind,
    this.action,
  });
}
