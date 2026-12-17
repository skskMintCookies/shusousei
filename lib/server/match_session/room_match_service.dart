// 準備完了から提出・ターン解決・演出同期までの通信上の進行を、ホストの対戦エンジンと接続します。


import '../engine/types.dart';
import '../models/card_data.dart';
import '../models/move.dart';
import 'player_conn.dart';
import 'room.dart';
import 'room_broadcaster.dart';
import 'room_config.dart';
import 'room_outcome.dart';
import 'room_timers.dart';
import 'room_reason_ja.dart';
import 'seat.dart';


/// ターン解決時に使った両席の配置と、ダメージ計算結果を配信まで保持する組です。
class TurnResolutionWithMoves {
  
  /// 解決したターン番号、各枠の勝敗、両席のダメージ内訳です。
  final TurnResolution resolution;

  
  /// 解決時の A 席の確定配置です。
  ///
  /// 手動提出と自動補完を区別しません。
  final Move aMove;

  
  /// 解決時の B 席の確定配置です。
  ///
  /// 手動提出と自動補完を区別しません。
  final Move bMove;

  
  /// セッションから提出内容を消した後も、同じターンの結果と配置を一緒に配信できるよう保持します。
  const TurnResolutionWithMoves({
    required this.resolution,
    required this.aMove,
    required this.bMove,
  });
}


/// 各席からの準備・選択・確定・演出完了と、期限切れを試合の状態遷移に結び付ける処理です。
///
/// 各要求がどの部屋・席から届いたかは呼び出し元が判定し、カードの相性やライフの計算は
/// 部屋のエンジンに委ねます。試合状態はこのサービスでなく部屋に保持します。
class RoomMatchService {
  
  /// 両席の準備が揃ったとき、新しい山札を作る元となるカード定義です。
  final List<CardData> allCards;

  
  /// 提出・準備・演出完了の待機時間を管理するタイマー操作です。
  final RoomTimers timers;

  
  /// ターン結果や席別の状態を参加者に届ける配信先です。
  final RoomBroadcaster broadcaster;

  
  /// 期限切れで通常のルール計算を行わずに試合を終えるときの裁定先です。
  final RoomOutcome outcome;

  
  /// 受理した操作を部屋の最終操作時刻に反映する処理です。
  final void Function(MatchSession room) touch;

  
  /// カード定義と、セッション管理が所有する期限・配信・終了処理を関連付けます。
  RoomMatchService({
    required this.allCards,
    required this.timers,
    required this.broadcaster,
    required this.outcome,
    required this.touch,
  });

  
  /// ロビーでまだ準備していない [p] を準備済みにし、両席が準備済みになれば [room] の試合を開始します。
  ///
  /// 準備済みの席が片方だけなら応答期限を設定し、期限時点でも片方だけならその準備を取り消して通知します。
  /// 両席が準備済みでも試合数が上限ならエラーを通知し、新しい試合状態は作りません。
  void setReady(MatchSession room, PlayerConn p) {
    
    if (room.state != null) return;

    
    if (p.ready) return;
    p.ready = true;
    touch(room);

    
    final bothReady = room.a?.ready == true && room.b?.ready == true;
    if (bothReady) {
      
      timers.cancelReadyWaitTimer(room);

      
      
      if (room.matchNumber >= RoomConfig.maxMatches) {
        broadcaster.sendErrorToRoom(room, maxMatchesReached);
        return;
      }

      
      
      room.state = room.engine.newGame(allCards);

      
      room.pendingA = null;
      room.pendingB = null;

      room.awaitingRevealDone = false;
      room.awaitingRevealForTurn = null;
      room.revealDoneA = false;
      room.revealDoneB = false;
      timers.cancelRevealSyncTimer(room);

      
      room.draftA = {'left': null, 'mid': null, 'right': null};
      room.draftB = {'left': null, 'mid': null, 'right': null};

      
      room.startedAt = DateTime.now();

      
      room.seriesStartedAt ??= room.startedAt;

      
      room.seriesTimeCapTriggered = false;
      room.matchTimeCapTriggered = false;

      
      room.matchTimeCapExpireTimer?.cancel();
      room.matchTimeCapExpireTimer = null;

      
      room.matchNumber += 1;

      
      // 最初のターンは演出待ちを挟まず、提出タイマーを開始してから期限を含む状態を配信します。
      _startTurnTimer(room);
      broadcaster.broadcastState(room);
      return;
    }

    
    timers.startReadyWaitTimer(
      room,
      readySeatWire: p.seat.wire,
      
      
      duration: RoomConfig.readyWait,
      
      
      onExpired: (readySeatWire) {
        
        if (room.state != null) return;

        
        final aReady = room.a?.ready == true;
        
        final bReady = room.b?.ready == true;
        
        if (aReady == bReady) {
          
          timers.cancelReadyWaitTimer(room);
          return;
        }

        
        final readySeat = aReady ? Seat.a : Seat.b;
        
        final readyPlayer = readySeat == Seat.a ? room.a : room.b;
        if (readyPlayer != null) {
          readyPlayer.ready = false;
        }

        broadcaster.broadcastReadyWaitExpired(room, readySeat);

        touch(room);
        
        timers.cancelReadyWaitTimer(room);

        broadcaster.broadcastState(room);
      },
    );

    broadcaster.broadcastState(room);
  }

  
  /// [p] の選択途中の 3 枠をまとめて置き換え、両席に選択状況を通知します。
  ///
  /// 進行中で [turn] が一致し、演出完了待ちでない場合だけ受理します。
  /// [left]・[mid]・[right] の省略、`null`、手札にない ID は未選択として扱います。重複はここでは検査しません。
  void updateDraftMove(
    MatchSession room,
    PlayerConn p, {
    required int turn,
    String? left,
    String? mid,
    String? right,
  }) {
    if (room.awaitingRevealDone) return;
    
    if (room.state == null) return;

    
    if (room.state!.finished) return;

    
    if (room.state!.turn != turn) return;

    
    touch(room);

    
    final hand = (p.seat == Seat.a) ? room.state!.a.hand : room.state!.b.hand;
    
    
    String? safe(String? id) => (id != null && hand.contains(id)) ? id : null;

    
    
    final draft = {'left': safe(left), 'mid': safe(mid), 'right': safe(right)};
    if (p.seat == Seat.a) room.draftA = draft;
    if (p.seat == Seat.b) room.draftB = draft;

    broadcaster.broadcastState(room);
  }

  
  
  
  
  
  
  
  /// [p] が [turn] に提出した [move] をその席の確定配置として保持します。
  ///
  /// 演出待ちなら無視します。それ以外では開始前・終了後・ターン不一致を [StateError] とします。
  /// この席の連続期限切れ回数と下書きを消します。相手の提出前なら再提出で配置を置き換えます。
  /// 両席が揃った時点でエンジンが ID を検証します。
  void submitMove(
    MatchSession room,
    PlayerConn p, {
    required int turn,
    required Move move,
  }) {
    if (room.awaitingRevealDone) {
      return;
    }
    if (room.state == null) throw StateError('Game not started');
    if (room.state!.finished) throw StateError('Game finished');
    if (room.state!.turn != turn) throw StateError('turn mismatch');

    
    touch(room);

    
    if (p.seat == Seat.a) room.state!.a.consecutiveTimeouts = 0;
    if (p.seat == Seat.b) room.state!.b.consecutiveTimeouts = 0;

    
    
    if (p.seat == Seat.a) {
      room.draftA = {'left': null, 'mid': null, 'right': null};
    }
    if (p.seat == Seat.b) {
      room.draftB = {'left': null, 'mid': null, 'right': null};
    }
    if (p.seat == Seat.a) room.pendingA = move;
    if (p.seat == Seat.b) room.pendingB = move;

    if (_bothMovesReady(room)) {

      // 両者が提出済みであることを先に配信します。解決後は確定配置が消えるため、この状態とは区別します。
      timers.cancelTurnTimer(room);
      
      broadcaster.broadcastState(room);

      
      final resolved = _resolveIfReady(room);
      broadcaster.broadcastTurnResultAndState(
        room,
        resolution: resolved.resolution,
        aMove: resolved.aMove,
        bMove: resolved.bMove,
      );
      if (room.state!.finished) {
        broadcaster.broadcastGameOver(room);
      }
    } else {
      broadcaster.broadcastState(room);
    }
  }

  /// [p] からの演出完了を記録し、両席の通知が揃った時点で次の提出期限を開始します。
  ///
  /// [turn] は演出を表示したターンではなく、解決後に進んだターン番号です。
  /// 終了後、待機していない場合、対象ターンが異なる場合の通知は無視します。
  void revealDone(MatchSession room, PlayerConn p, {required int turn}) {
    final s = room.state;
    if (s == null || s.finished) return;
    if (!room.awaitingRevealDone) return;
    if (room.awaitingRevealForTurn != turn) return;
    if (s.turn != turn) return;

    touch(room);

    if (p.seat == Seat.a) {
      room.revealDoneA = true;
    }
    if (p.seat == Seat.b) {
      room.revealDoneB = true;
    }

    if (!(room.revealDoneA && room.revealDoneB)) {
      broadcaster.broadcastState(room);
      return;
    }

    room.awaitingRevealDone = false;
    room.awaitingRevealForTurn = null;
    room.revealDoneA = false;
    room.revealDoneB = false;
    timers.cancelRevealSyncTimer(room);

    _startTurnTimer(room);
    broadcaster.broadcastState(room);
  }

  
  
  
  
  
  
  
  
  
  

  
  
  /// 手動または自動で両席の確定配置が揃っているかどうか。
  bool _bothMovesReady(MatchSession room) =>
      room.pendingA != null && room.pendingB != null;

  
  
  /// 試合状態と両席の確定配置を前提にエンジンを呼び、配信用の結果と配置を返します。
  ///
  /// 解決後に提出を消し、続行する場合は次ターンの提出タイマーではなく演出同期タイマーを開始します。
  /// 終了なら同期を解除します。エンジンの配置検証で発生した例外は捕捉しません。
  TurnResolutionWithMoves _resolveIfReady(MatchSession room) {
    
    final s = room.state!;
    
    final aMove = room.pendingA!;
    
    final bMove = room.pendingB!;
    
    timers.cancelTurnTimer(room);
    timers.cancelRevealSyncTimer(room);

    final res = room.engine.resolveTurn(s, aMove, bMove);
    room.pendingA = null;
    room.pendingB = null;

    if (!s.finished) {
      room.awaitingRevealDone = true;
      room.awaitingRevealForTurn = s.turn;
      room.revealDoneA = false;
      room.revealDoneB = false;
      timers.startRevealSyncTimer(
        room,
        turn: s.turn,
        duration: RoomConfig.revealSyncTimeout,
        onTimeout: () {
          final st = room.state;
          if (st == null || st.finished) return;
          if (!room.awaitingRevealDone) return;
          if (room.awaitingRevealForTurn != st.turn) return;

          // 一方だけ未応答なら応答済みの席の勝ち、両方未応答なら引き分けとして試合を終えます。
          final missingA = !room.revealDoneA;
          final missingB = !room.revealDoneB;
          if (missingA && !missingB) {
            outcome.forceWin(room, winner: Seat.b, reason: revealSyncForfeit);
            return;
          }
          if (missingB && !missingA) {
            outcome.forceWin(room, winner: Seat.a, reason: revealSyncForfeit);
            return;
          }
          outcome.forceDraw(room, reason: revealSyncForfeit);
        },
      );
    } else {
      room.awaitingRevealDone = false;
      room.awaitingRevealForTurn = null;
      room.revealDoneA = false;
      room.revealDoneB = false;
      timers.cancelRevealSyncTimer(room);
    }
    return TurnResolutionWithMoves(resolution: res, aMove: aMove, bMove: bMove);
  }

  
  
  /// 現在のターンに提出期限を設定し、期限切れ時は未提出席の下書きから配置を補完します。
  ///
  /// 2 回連続で期限を超えた席があればターン解決前に敗北とします。該当しなければ
  /// 補完後の配置で通常どおり解決し、結果・状態と、必要なら試合終了を配信します。
  void _startTurnTimer(MatchSession room) {
    
    final s = room.state;
    if (s == null || s.finished) return;

    timers.startTurnTimer(
      room,
      turn: s.turn,
      
      
      duration: RoomConfig.turnTimeout,
      onTimeout: () {
        
        final st = room.state;
        if (st == null || st.finished) return;

        
        final aTimedOut = room.pendingA == null;
        
        final bTimedOut = room.pendingB == null;

        
        if (!aTimedOut && !bTimedOut) return;

        
        if (aTimedOut) {
          
          st.a.consecutiveTimeouts += 1;
          room.pendingA = room.engine.autoCompleteMove(
            st.a,
            left: room.draftA['left'],
            mid: room.draftA['mid'],
            right: room.draftA['right'],
          );
          
          room.draftA = {'left': null, 'mid': null, 'right': null};
        }
        if (bTimedOut) {
          
          st.b.consecutiveTimeouts += 1;
          room.pendingB = room.engine.autoCompleteMove(
            st.b,
            left: room.draftB['left'],
            mid: room.draftB['mid'],
            right: room.draftB['right'],
          );
          
          room.draftB = {'left': null, 'mid': null, 'right': null};
        }

        
        // A 席を先に検査するため、両席が同時に 2 回目の期限切れとなった場合は B 席の勝ちになります。
        if (st.a.consecutiveTimeouts >= 2) {
          outcome.forceWin(room, winner: Seat.b, reason: timeoutForfeit);
          return;
        }
        if (st.b.consecutiveTimeouts >= 2) {
          outcome.forceWin(room, winner: Seat.a, reason: timeoutForfeit);
          return;
        }

        
        final resolved = _resolveIfReady(room);
        broadcaster.broadcastTurnResultAndState(
          room,
          resolution: resolved.resolution,
          aMove: resolved.aMove,
          bMove: resolved.bMove,
        );
        if (room.state!.finished) {
          broadcaster.broadcastGameOver(room);
        }
      },
    );
  }
}
