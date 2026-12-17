// 通信層が受け取ったカードカタログを画面用に変換し、ロビーと対戦画面が同じ一覧の準備完了を待てるようにします。


import 'dart:async';

import '../../domain/entities/card.dart';
import '../assets/card_data_dto.dart';




/// 受信済みの全カードとその版をメモリに保持する共有リポジトリです。
///
/// データを自ら要求するのではなく、通信層からの [acceptFromServerPayload] または [completeError] で待機中の呼び出しを完了させます。
class CardCatalogRepository {
  CardCatalogRepository._();

  /// 接続をまたいでロビー、対戦画面、通信層が参照するインスタンスです。
  static final CardCatalogRepository instance = CardCatalogRepository._();

  /// `null` は未取得です。空の配列を正常に受け取った場合は取得済みです。
  List<CardEntity>? _cards;
  /// 採用したペイロードの版です。版のない配列を受け取った場合も `null` です。
  String? _version;
  /// 同時に一覧を待つ呼び出しで共有する完了通知です。
  Completer<List<CardEntity>>? _waiter;
  /// 最初の待機呼び出しが指定した期限を計るタイマーです。
  Timer? _timeoutTimer;

  
  /// 既知の内容を再要求するときに送る版識別子です。版が不明なら `null` です。
  String? get version => _version;

  
  /// カードの一覧を一度受け取ったかどうかを示します。件数は問いません。
  bool get isLoaded => _cards != null;

  
  /// 未取得ならタイマーを解除し、現在の待機だけを [error] で終了させます。
  ///
  /// 取得済みのキャッシュは変更せず、失敗を次の待機に持ち越しません。
  void completeError(Object error, [StackTrace? stackTrace]) {
    if (_cards != null) return;
    _timeoutTimer?.cancel();
    _timeoutTimer = null;
    final w = _waiter;
    if (w != null && !w.isCompleted) {
      w.completeError(error, stackTrace);
      _waiter = null;
    }
  }

  
  
  /// 一覧の取得済みならその値を、未取得なら受信または失敗で完了する Future を返します。
  ///
  /// 同時に呼ぶと同じ待機を共有し、先に指定された [timeout] が適用されます。期限内に届かなければ [TimeoutException] で終了します。
  Future<List<CardEntity>> waitUntilLoaded({
    Duration timeout = const Duration(seconds: 10),
  }) {
    final existing = _cards;
    if (existing != null) return Future.value(existing);
    _waiter ??= Completer<List<CardEntity>>();

    
    _timeoutTimer ??= Timer(timeout, () {
      completeError(
        TimeoutException(
          'card_catalog was not received within $timeout',
          timeout,
        ),
      );
    });
    return _waiter!.future;
  }

  
  /// [payload] のカード配列を変換し、一覧と版を更新して待機を完了させます。
  ///
  /// 配列そのもの、`cards` を持つマップ、またはそれを `payload` に持つマップを読み取ります。取得済みの同一版は再変換しません。
  void acceptFromServerPayload(Object? payload) {
    Object? p = payload;
    if (p is Map && p['payload'] is Map) {
      p = (p['payload'] as Map);
    }

    final String? incomingVersion;
    final Object? rawCards;

    if (p is Map) {
      incomingVersion = p['version'] as String?;
      rawCards = p.containsKey('cards') ? p['cards'] : p;
    } else {
      incomingVersion = null;
      rawCards = p;
    }

    
    if (_cards != null &&
        incomingVersion != null &&
        incomingVersion == _version) {
      return;
    }

    // 配列が省略された応答は、既存の一覧があれば何も変更しません。初回取得では一覧として扱えません。
    if (rawCards is! List) {
      if (_cards != null) return;
      throw FormatException(
        'card_catalog payload does not contain a List (cards)',
      );
    }

    // 全カードの変換が成功してからキャッシュを置き換えるため、不正な一枚で一部だけが反映されることはありません。
    final cards = _parseCards(rawCards);
    _cards = cards;
    _version = incomingVersion;
    _timeoutTimer?.cancel();
    _timeoutTimer = null;
    _waiter?.complete(cards);
    _waiter = null;
  }

  /// 入力順を保ってカード定義に変換します。オブジェクト以外の要素は [FormatException]、フィールド型の不一致は型エラーになります。
  List<CardEntity> _parseCards(List rawList) {
    final dtos = rawList
        .map((e) {
          if (e is Map<String, dynamic>) {
            return CardData.fromJson(e);
          }
          if (e is Map) {
            return CardData.fromJson(e.cast<String, dynamic>());
          }
          throw FormatException('card_catalog element is not a JSON object');
        })
        .toList(growable: false);

    return dtos.map(_toEntity).toList(growable: false);
  }

  /// [dto] の識別子と名称をそのまま画面用の [CardEntity] に写します。
  CardEntity _toEntity(CardData dto) {
    return CardEntity(
      id: dto.id,
      cardName: dto.cardName,
      cardType: dto.cardType,
      effectId: dto.effectId,
      effectName: dto.effectName,
      attrId: dto.attrId,
      attrName: dto.attrName,
    );
  }
}
