// ホストの対戦セッション内で席と接続端点を対応付け、席別に組み立てたイベントを送信します。


import 'dart:convert';

import '../transport/transport_endpoint.dart';

import 'seat.dart';


/// 参加者の席・表示名・準備状態と、その参加者に応答する端点です。
class PlayerConn {
  
  /// 現在の応答先です。
  ///
  /// 切断処理で `null` になり、その後の [send] は何も送りません。
  TransportEndpoint? ws;

  
  /// マッチング要求から前後の空白を取り除いて登録した表示名です。
  final String name;

  
  /// セッション内で自席の手札と要求を区別する識別子です。
  final Seat seat;

  
  /// この席が試合開始前に準備完了を送ったかどうか。
  bool ready = false;

  
  /// 指定した参加者を未準備の状態で席と通信端点に結び付けます。
  PlayerConn({
    required this.ws,
    required this.name,
    required this.seat,
  });

  
  /// 接続中なら [msg] を JSON 文字列にして端点に渡します。
  ///
  /// 送信完了や受信確認を待たず、エンコード時や端点呼び出し時の例外は捕捉しません。
  void send(Map<String, dynamic> msg) {
    final ch = ws;
    if (ch == null) return;
    ch.sink.add(jsonEncode(msg));
  }
}
