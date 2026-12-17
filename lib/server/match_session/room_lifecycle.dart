// 接続の終了や経過時間に応じて、ホストの部屋を無効試合・裁定勝ち・セッション終了へ移します。


import '../transport/transport_endpoint.dart';

import 'player_conn.dart';
import 'room.dart';
import 'room_broadcaster.dart';
import 'room_config.dart';
import 'room_outcome.dart';
import 'room_timers.dart';
import 'room_reason_ja.dart';
import 'seat.dart';


/// セッションの活動時刻、切断時の裁定、期限到達後の接続と登録の解放を扱う管理役です。
class RoomLifecycle {
  
  /// セッション管理と共有する、セッション ID をキーにした部屋の登録表です。
  final Map<String, MatchSession> roomsByCode;

  
  /// 部屋を閉じる予約と、閉じる時点での全タイマーの取消しに使う管理役です。
  final RoomTimers timers;

  
  /// 部屋を閉じる理由を接続が残っている席へ送る配信担当です。
  final RoomBroadcaster broadcaster;

  
  /// 期限切れや切断による引き分け・勝敗・無効試合の裁定先です。
  final RoomOutcome outcome;

  
  /// セッション管理側で端点から席を逆引きする索引を解除する処理です。
  final void Function(TransportEndpoint ws) removeConnIndex;

  
  /// 部屋を登録するマップを共有し、索引の解除をその所有者に委ねます。
  RoomLifecycle({
    required this.roomsByCode,
    required this.timers,
    required this.broadcaster,
    required this.outcome,
    required this.removeConnIndex,
  });

  
  /// [room] の最終操作時刻をホストの現在時刻に更新します。
  void touch(MatchSession room) {
    room.lastActionAt = DateTime.now();
  }

  
  /// 呼び出し時点の経過時間を調べ、該当する部屋を閉じるか、上限超過後の終了を予約します。
  ///
  /// 両席とも未登録の部屋、入室待ち、ロビー・試合後の無操作、シリーズ上限、個別試合上限の順に判定します。
  /// このメソッドは定期実行を登録しません。
  void sweepExpiredRooms() {
    
    final now = DateTime.now();

    
    // 期限到達で登録表を変更するため、走査対象の部屋だけを先に写します。
    for (final room in roomsByCode.values.toList()) {
      
      if (room.a == null && room.b == null) {
        roomsByCode.remove(room.sessionId);
        continue;
      }

      
      final hasTwo = room.hasTwoPlayers;

      
      if (!hasTwo &&
          now.difference(room.createdAt) >= RoomConfig.roomIdleBeforeJoin) {
        expireRoom(room, reason: roomIdleBeforeJoin);
        continue;
      }

      
      final isLobby = room.isLobby;

      
      final isPostGame = room.isPostGame;

      
      if (hasTwo &&
          (isLobby || isPostGame) &&
          now.difference(room.lastActionAt) >=
              RoomConfig.roomIdleAfterBothJoined) {
        expireRoom(room, reason: roomIdleAfterJoin);
        continue;
      }

      
      
      // 両方の上限を同時に超えてもシリーズ側を優先し、同じ部屋の終了を二重に予約しません。
      if (room.seriesStartedAt != null &&
          now.difference(room.seriesStartedAt!) >= RoomConfig.hardCap) {
        
        if (!room.seriesTimeCapTriggered) {
          
          room.seriesTimeCapTriggered = true;

          
          if (room.isMatchRunning) {
            outcome.forceDraw(room, reason: seriesTimeCap);
          }

          
          timers.scheduleSeriesCapExpire(
            room,
            delay: RoomConfig.closeAfterCapDelay,
            onExpire: () {
              
              final stillExists = roomsByCode[room.sessionId] == room;
              if (stillExists) {
                expireRoom(room, reason: seriesTimeCap);
              }
            },
          );
        }
        continue;
      }

      
      
      if (room.state != null &&
          room.startedAt != null &&
          now.difference(room.startedAt!) >= RoomConfig.hardCap) {
        
        if (!room.matchTimeCapTriggered) {
          room.matchTimeCapTriggered = true;

          
          outcome.forceDraw(room, reason: matchTimeCap);

          
          timers.scheduleMatchCapExpire(
            room,
            delay: RoomConfig.closeAfterCapDelay,
            onExpire: () {
              
              final stillExists = roomsByCode[room.sessionId] == room;
              if (stillExists) {
                expireRoom(room, reason: matchTimeCap);
              }
            },
          );
        }
        continue;
      }
    }
  }

  
  /// 切断した [p] の端点と逆引き登録を外し、[room] の進行状況に応じて裁定します。
  ///
  /// 開始前は部屋を閉じます。第 1 ターンの無効条件を満たす場合以外は、
  /// 終了済みの試合状態が残っている場合も含め、相手席を勝者として通知します。
  void onSocketClosed(MatchSession room, PlayerConn p) {
    final oldWs = p.ws;
    if (oldWs != null) {
      removeConnIndex(oldWs);
    }
    p.ws = null;

    touch(room);

    if (room.state == null) {
      expireRoom(room, reason: disconnectBeforeStart);
      return;
    }

    if (_shouldNoContestOnDisconnect(room, p)) {
      outcome.noContest(room, reason: earlyDisconnectNoContest);
      return;
    }

    outcome.forceWin(room, winner: p.seat.opponent, reason: disconnectForfeit);
  }

  
  /// 未終了の第 1 ターンで両席の捨て札が空、かつ切断した席が未提出かどうか。
  ///
  /// 相手席が既に確定配置を送ったかどうかは条件に含みません。
  bool _shouldNoContestOnDisconnect(MatchSession room, PlayerConn disconnectedPlayer) {
    
    final s = room.state;

    
    if (s == null) return false;

    
    if (s.finished) return false;

    
    if (s.turn != 1) return false;

    
    if (s.a.discard.isNotEmpty || s.b.discard.isNotEmpty) return false;

    
    final pending =
        (disconnectedPlayer.seat == Seat.a) ? room.pendingA : room.pendingB;
    if (pending != null) return false;

    
    
    return true;
  }

  
  /// [room] のタイマーを止め、[reason] を通知してから端点の索引を外し、両席の送信口に終了を要求して部屋の登録を解除します。
  void expireRoom(MatchSession room, {required String reason}) {

    
    timers.cancelAll(room);

    
    
    broadcaster.sendErrorToRoom(room, reason);

    
    final aWs = room.a?.ws;
    if (aWs != null) removeConnIndex(aWs);
    final bWs = room.b?.ws;
    if (bWs != null) removeConnIndex(bWs);

    
    room.a?.ws?.sink.close();
    room.b?.ws?.sink.close();

    
    roomsByCode.remove(room.sessionId);
  }
}
