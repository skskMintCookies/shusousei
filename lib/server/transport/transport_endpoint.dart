// ホストから同じ端末内のクライアントと Nearby の相手端末へ応答を返すための送信境界です。

/// サーバーが参加者と送信先を対応付ける接続端点です。
abstract class TransportEndpoint {
  /// この参加者に応答を送る窓口です。
  TransportSink get sink;
}

/// 通信方式をセッション管理から分離するためのテキスト送信先です。
abstract class TransportSink {
  /// JSON に変換済みのメッセージ [data] を送信先に渡します。
  ///
  /// 相手側の受信完了を待つインターフェースではありません。
  void add(String data);

  /// 接続の終了を要求します。
  ///
  /// [closeCode] と [closeReason] の取り扱いは実装に委ねます。Nearby 用の
  /// 相手端末向け実装は切断を要求し、同じ端末内の送信先では何もしません。
  void close([int? closeCode, String? closeReason]);
}
