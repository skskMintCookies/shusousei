// アプリケーション層でカード一覧の取得を表す契約です。現在の対戦画面はリポジトリを直接利用します。


import '../../domain/entities/card.dart';

/// 取得元から切り離してカード定義の一覧を要求するインターフェースです。
abstract class CardCatalogPort {
  /// 取得した全カードを返します。キャッシュ、並び順、失敗時の扱いは規定しません。
  Future<List<CardEntity>> loadAll();
}
