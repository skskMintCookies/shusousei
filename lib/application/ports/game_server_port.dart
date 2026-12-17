// ロビーと対戦画面が使う通信境界です。画面は通信方式ではなく、要求と通知の型を扱います。


import '../../infrastructure/nearby/protocol_messages.dart';


/// クライアントの要求送信、サーバー通知の購読、接続終了をまとめた契約です。
abstract class GameServerPort {

  
  /// ロビーと対戦画面が購読する、種別と受信データを持つ通知のストリームです。
  Stream<ServerMessage> get messages;

  
  /// [msg] の送信を実装側に委ねます。サーバーによる受理や対戦結果の通知を待つ契約ではありません。
  Future<void> send(ClientMessage msg);

  
  /// 通信の利用を終了します。画面間で接続を引き継ぐ場合は引き継ぎ元から呼びません。
  Future<void> close();
}
