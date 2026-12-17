// 属性相性による通常決着とは別に、期限切れ・切断・降参による勝敗と無効試合を処理します。


import 'room.dart';
import 'room_broadcaster.dart';
import 'room_timers.dart';
import 'seat.dart';


/// ルール計算を行わずに試合の終了状態を設定し、理由を添えて両席に通知する裁定処理です。
class RoomOutcome {
  
  /// 配置・演出の監視を止め、無効試合では準備待ちも解消するタイマー管理です。
  final RoomTimers timers;

  
  
  
  /// 席別の最終状態またはロビー状態の配信先です。
  final RoomBroadcaster broadcaster;

  
  
  /// セッションで共有するタイマーと配信処理を受け取ります。
  const RoomOutcome({required this.timers, required this.broadcaster});

  
  
  
  
  
  
  
  
  /// 試合状態がある場合、勝者なしの終了状態にして [reason] 付きの終了通知を送ります。
  ///
  /// ライフやターンを変更せず、提出期限と演出期限を取り消します。
  void forceDraw(MatchSession room, {required String reason}) {
    
    
    if (room.state == null) {
      return;
    }

    
    room.state!.finished = true;

    
    
    room.state!.winner = null;

    
    
    timers.cancelTurnTimer(room);
    timers.cancelRevealSyncTimer(room);

    
    broadcaster.broadcastGameOver(room, reason: reason);
  }

  
  
  
  
  
  
  
  
  
  /// 試合状態がある場合、[winner] を勝者にして [reason] 付きの終了通知を送ります。
  ///
  /// 既に終了済みかは検査しません。提出期限と演出期限は取り消しますが、部屋の接続は閉じません。
  void forceWin(MatchSession room, {required Seat winner, required String reason}) {
    
    
    if (room.state == null) {
      return;
    }

    
    room.state!.finished = true;

    
    
    room.state!.winner = winner.wire;

    
    timers.cancelTurnTimer(room);
    timers.cancelRevealSyncTimer(room);

    
    broadcaster.broadcastGameOver(room, reason: reason);
  }

  
  
  
  
  
  
  
  
  /// [room] を未準備のロビーに戻し、勝敗ではなく [reason] 付きの無効試合を通知します。
  ///
  /// 試合状態、提出・演出の待ち、開始時刻、期限とその予約を破棄します。席の登録は残し、
  /// 開始済みの試合数からこの 1 試合を除いて、無効通知に続いてロビー状態を送ります。
  void noContest(MatchSession room, {required String reason}) {
    
    timers.cancelTurnTimer(room);
    timers.cancelRevealSyncTimer(room);

    
    room.state = null;

    
    
    room.pendingA = null;
    room.pendingB = null;

    room.awaitingRevealDone = false;
    room.awaitingRevealForTurn = null;
    room.revealDoneA = false;
    room.revealDoneB = false;

    
    
    
    
    
    room.draftA = {'left': null, 'mid': null, 'right': null};
    room.draftB = {'left': null, 'mid': null, 'right': null};

    
    
    room.startedAt = null;
    room.seriesStartedAt = null;

    
    
    room.seriesTimeCapTriggered = false;
    room.seriesTimeCapExpireTimer?.cancel();
    room.seriesTimeCapExpireTimer = null;

    
    
    room.matchTimeCapTriggered = false;
    room.matchTimeCapExpireTimer?.cancel();
    room.matchTimeCapExpireTimer = null;

    
    
    room.a?.ready = false;
    room.b?.ready = false;

    
    
    if (room.matchNumber > 0) room.matchNumber -= 1;

    
    timers.cancelReadyWaitTimer(room);
  
    
    
    
    broadcaster.broadcastNoContest(room, reason: reason);
  }
}
