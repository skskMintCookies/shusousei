// セッションの状態変化を共通イベントと席別の公開状態に分け、それぞれの接続端点へ送ります。


import '../engine/types.dart';
import '../models/move.dart';
import 'player_conn.dart';
import 'room.dart';
import 'room_events.dart';
import 'room_view.dart';
import 'seat.dart';


/// セッションで発生した通知を、対象の席の [PlayerConn] を通じて配信する処理です。
class RoomBroadcaster {

  
  /// [conn] だけに [message] をエラーとして送ります。
  void sendError(PlayerConn conn, String message) {
    conn.send(SessionEvents.error(message));
  }

  
  /// [room] の両席に同一のエラー理由を送ります。
  void sendErrorToRoom(MatchSession room, String message) {
    room.a?.send(SessionEvents.error(message));
    room.b?.send(SessionEvents.error(message));
  }

  
  /// 自分と相手の手札・捨て札の公開範囲が異なるため、[room] の状態を各席別に組み立てて送ります。
  void broadcastState(MatchSession room) {
    room.a?.send(SessionEvents.state(room, Seat.a));
    room.b?.send(SessionEvents.state(room, Seat.b));
  }

  
  /// 準備待ちが期限切れとなった [seat] を両者に知らせます。
  void broadcastReadyWaitExpired(MatchSession room, Seat seat) {
    final msg = SessionEvents.readyWaitExpired(seat: seat);
    room.a?.send(msg);
    room.b?.send(msg);
  }

  
  /// [resolution] と両者の実際の配置を両席へ送り、その後に解決後の席別状態を送ります。
  ///
  /// [aMove] と [bMove] は自動補完を含む確定配置です。捨て札で相手に伏せるカードも、
  /// このターン結果には ID を含めます。枠の勝敗は列挙値の
  /// インデックスで送るため、受信側も同じ順序の列挙型を使用します。
  void broadcastTurnResultAndState(
    MatchSession room, {
    required TurnResolution resolution,
    required Move aMove,
    required Move bMove,
  }) {
    
    final msg = SessionEvents.turnResult(

      
      turnNumber: resolution.turnNumber,

      
      aMove: aMove,
      bMove: bMove,

      
      aSlotResults: resolution.aSlotResults.map((e) => e.index).toList(),
      bSlotResults: resolution.bSlotResults.map((e) => e.index).toList(),

      
      baseDamageA: resolution.baseDamageA,
      baseDamageB: resolution.baseDamageB,

      
      bonusDamageA: resolution.bonusDamageA,
      bonusDamageB: resolution.bonusDamageB,

      
      reductionA: resolution.reductionA,
      reductionB: resolution.reductionB,

      
      finalDamageA: resolution.finalDamageA,
      finalDamageB: resolution.finalDamageB,
    );

    
    room.a?.send(msg);
    room.b?.send(msg);

    
    broadcastState(room);
  }

  
  /// 試合の勝者、[reason]、各席から見える最終状態を終了イベントとして送ります。
  void broadcastGameOver(MatchSession room, {String? reason}) {

    
    final winner = room.state?.winner;
    room.a?.send(
      SessionEvents.gameOver(
        winnerWire: winner,
        reason: reason,
        finalState: RoomView.build(room, Seat.a),
      ),
    );
    room.b?.send(
      SessionEvents.gameOver(
        winnerWire: winner,
        reason: reason,
        finalState: RoomView.build(room, Seat.b),
      ),
    );
  }

  
  /// 対象の [seat] だけに、セッション ID と割り当てられた席を知らせます。
  void sendSessionJoined(MatchSession room, Seat seat) {
    final conn = seat == Seat.a ? room.a : room.b;
    conn?.send(SessionEvents.sessionJoined(sessionId: room.sessionId, player: seat));
  }

  
  /// [reason] 付きの無効試合と席別のロビー状態を送り、続けて通常の状態通知も送ります。
  void broadcastNoContest(MatchSession room, {required String reason}) {
    room.a?.send(
      SessionEvents.noContest(
        reason: reason,
        state: RoomView.build(room, Seat.a),
      ),
    );
    room.b?.send(
      SessionEvents.noContest(
        reason: reason,
        state: RoomView.build(room, Seat.b),
      ),
    );
    broadcastState(room);
  }
}
