// 準備・提出・演出の各期限と、時間上限到達後の部屋終了をホストの単発タイマーで管理します。


import 'dart:async';

import 'room.dart';


/// 部屋ごとのタイマーを開始または取り消し、期限と対象ターンを対応付けます。
class RoomTimers {
  
  /// 配置の提出タイマーを止め、対象ターンとクライアントに知らせる期限も消します。
  void cancelTurnTimer(MatchSession room) {
    
    room.turnTimer?.cancel();

    
    room.turnTimer = null;

    
    room.turnTimerForTurn = null;

    
    room.turnDeadline = null;
  }

  /// 演出同期タイマーを止めて監視対象と期限を消します。
  ///
  /// 両席の受領フラグや論理的な待機状態は呼び出し側が更新します。
  void cancelRevealSyncTimer(MatchSession room) {
    room.revealSyncTimer?.cancel();
    room.revealSyncTimer = null;
    room.revealSyncDeadline = null;
    room.revealSyncForTurn = null;
  }

  /// 以前の演出期限を取り消し、[turn] の完了待ちを [duration] だけ監視します。
  ///
  /// 発火時にも監視対象が [turn] なら [onTimeout] を呼びます。勝敗の裁定は呼び出し側が行います。
  void startRevealSyncTimer(
    MatchSession room, {
    required int turn,
    required Duration duration,
    required void Function() onTimeout,
  }) {
    cancelRevealSyncTimer(room);
    room.revealSyncForTurn = turn;
    room.revealSyncDeadline = DateTime.now().add(duration);
    room.revealSyncTimer = Timer(duration, () {
      if (room.revealSyncForTurn != turn) return;
      onTimeout();
    });
  }

  
  /// 前の提出期限を取り消し、[turn] の期限と [onTimeout] を [duration] で設定します。
  ///
  /// 発火時にも同じターンが登録されている場合だけ、未提出席の処理へ進みます。
  void startTurnTimer(
    MatchSession room, {
    required int turn,
    required Duration duration,
    required void Function() onTimeout,
  }) {
    
    cancelTurnTimer(room);

    
    room.turnTimerForTurn = turn;

    
    room.turnDeadline = DateTime.now().add(duration);

    
    room.turnTimer = Timer(duration, () {
      
      if (room.turnTimerForTurn != turn) return;

      
      onTimeout();
    });
  }

  
  /// 単独準備の待機を取り消し、ロビーに表示する待機席と期限も消します。
  void cancelReadyWaitTimer(MatchSession room) {
    
    room.readyWaitTimer?.cancel();

    
    room.readyWaitTimer = null;

    
    room.readyWaitDeadline = null;

    
    room.readyWaitSeat = null;
  }

  
  /// 片方だけ準備を完了した [readySeatWire] を記録し、[duration] 後に [onExpired] にその席を渡します。
  void startReadyWaitTimer(
    MatchSession room, {
    required String readySeatWire,
    required Duration duration,
    required void Function(String readySeatWire) onExpired,
  }) {
    cancelReadyWaitTimer(room);

    
    room.readyWaitSeat = readySeatWire;
    room.readyWaitDeadline = DateTime.now().add(duration);
    room.readyWaitTimer = Timer(duration, () => onExpired(readySeatWire));
  }

  

  

  
  /// 以前の予約を取り消し、シリーズ上限の検出から [delay] 後に [onExpire] を呼びます。
  void scheduleSeriesCapExpire(
    MatchSession room, {
    required Duration delay,
    required void Function() onExpire,
  }) {
    room.seriesTimeCapExpireTimer?.cancel();
    room.seriesTimeCapExpireTimer = Timer(delay, onExpire);
  }

  
  /// 以前の予約を取り消し、個別試合の上限の検出から [delay] 後に [onExpire] を呼びます。
  void scheduleMatchCapExpire(
    MatchSession room, {
    required Duration delay,
    required void Function() onExpire,
  }) {
    room.matchTimeCapExpireTimer?.cancel();
    room.matchTimeCapExpireTimer = Timer(delay, onExpire);
  }

  
  /// 部屋の終了時に準備・提出・演出・時間上限に関連するタイマーをまとめて取り消します。
  void cancelAll(MatchSession room) {
    cancelTurnTimer(room);
    cancelRevealSyncTimer(room);
    cancelReadyWaitTimer(room);
    room.matchTimeCapExpireTimer?.cancel();
    room.matchTimeCapExpireTimer = null;
    room.seriesTimeCapExpireTimer?.cancel();
    room.seriesTimeCapExpireTimer = null;
  }
}
