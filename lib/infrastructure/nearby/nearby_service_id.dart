// Nearby の広告側と探索側が同じ合言葉で同じサービスを指定するための識別子を生成します。

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../app_config.dart';

/// 通信版、区切り文字 `::`、[passphrase] を連結し、UTF-8 の SHA-256 から探索サービス ID を作ります。
///
/// 固定の接頭辞にダイジェストの先頭 16 桁の十六進文字を付加します。この関数では合言葉の空白や大文字・小文字を正規化しません。
String nearbyServiceId(String passphrase) {
  final seed = '${AppConfig.matchProtocolVersion}::$passphrase';
  final digest = sha256.convert(utf8.encode(seed)).toString();
  final short = digest.substring(0, 16);
  return 'com.example.shusousei.m.$short';
}
