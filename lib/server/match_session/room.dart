// マッチング成立後、参加者・対戦エンジン・制限時間を一つのホスト側セッションにまとめます。


import 'dart:async';

import '../engine/engine.dart';
import '../engine/state.dart';
import '../models/move.dart';
import 'player_conn.dart';
import 'room_config.dart';


/// ホストがセッション ID ごとに保持する 2 席分の対戦状態です。
///
/// [state] がない間はロビー、生成後は試合中または試合後となります。提出中の配置と
/// 演出完了の同期は、カードルールの状態とは別にこのオブジェクトが保持します。
class MatchSession {
  
  /// 待機者の組み合わせが成立したときに発行されるセッションの識別子です。
  final String sessionId;

  
  /// 先に待機した参加者です。
  ///
  /// 未割り当てなら `null` です。
  PlayerConn? a;

  
  /// 後から組み合わされた参加者です。
  ///
  /// 未割り当てなら `null` です。
  PlayerConn? b;

  
  /// 両席の準備完了で生成する試合状態です。
  ///
  /// 開始前と無効試合後は `null` です。
  GameState? state;

  
  /// このセッションで配札、時間切れの配置補完、ターン解決を行うエンジンです。
  final ShusouseiEngine engine;

  
  /// 解決待ちの A 席の確定配置です。
  ///
  /// 未提出または解決後は `null` です。
  Move? pendingA;

  
  /// 解決待ちの B 席の確定配置です。
  ///
  /// 未提出または解決後は `null` です。
  Move? pendingB;

  
  /// A 席の選択途中のカード ID です。
  ///
  /// `left`・`mid`・`right` の各値が `null` なら未選択です。
  Map<String, String?> draftA = {'left': null, 'mid': null, 'right': null};

  
  /// B 席の選択途中のカード ID です。
  ///
  /// 提出期限までに埋まらなかった枠は自動補完の対象となります。
  Map<String, String?> draftB = {'left': null, 'mid': null, 'right': null};

  
  /// ホスト時計での提出期限です。
  ///
  /// タイマーを取り消すと `null` になり、公開状態にも反映されます。
  DateTime? turnDeadline;

  /// 次のターンを開始する前に、両席から結果演出の完了通知を待っているかどうか。
  bool awaitingRevealDone = false;

  /// 完了通知と照合する次のターン番号です。
  ///
  /// 通常の選択中は `null` です。
  int? awaitingRevealForTurn;

  /// 現在の演出待ちで A 席の完了通知を受理したかどうか。
  bool revealDoneA = false;

  /// 現在の演出待ちで B 席の完了通知を受理したかどうか。
  bool revealDoneB = false;

  /// 演出完了の待ち時間を制限する単発タイマーです。
  Timer? revealSyncTimer;

  /// ホスト時計での演出完了の期限です。
  ///
  /// 監視を取り消すと `null` です。
  DateTime? revealSyncDeadline;

  /// [revealSyncTimer] に登録したターン番号です。
  ///
  /// 古いタイマーの通知を識別します。
  int? revealSyncForTurn;

  
  /// 部屋が作成された時刻です。
  ///
  /// 両席が揃うまでの期限の起点です。
  final DateTime createdAt = DateTime.now();

  
  /// 現在の試合を開始した時刻です。
  ///
  /// 開始前と無効試合後は `null` です。
  DateTime? startedAt;

  
  /// シリーズ内で最初に試合を開始した時刻です。
  ///
  /// 無効試合でリセットします。
  DateTime? seriesStartedAt;

  
  
  /// シリーズ上限に対する終了処理をこの部屋に予約済みかどうか。
  bool seriesTimeCapTriggered = false;

  
  /// シリーズ上限の検出後、猶予を置いて部屋を閉じるタイマーです。
  Timer? seriesTimeCapExpireTimer;

  
  
  /// 個別試合の上限に対する終了処理を予約済みかどうか。
  bool matchTimeCapTriggered = false;

  
  /// 個別試合の上限の検出後、猶予を置いて部屋を閉じるタイマーです。
  Timer? matchTimeCapExpireTimer;

  
  /// 参加・準備・対戦操作・切断などで更新する、無操作期限の基準時刻です。
  DateTime lastActionAt = DateTime.now();

  
  /// 現在の提出期限に未提出の席を処理する単発タイマーです。
  Timer? turnTimer;

  
  /// [turnTimer] に対応するターン番号です。
  ///
  /// 取り消し時は `null` です。
  int? turnTimerForTurn;

  
  /// 片方の席だけが準備完了のときに応答を待つ単発タイマーです。
  Timer? readyWaitTimer;

  
  /// [readyWaitTimer] の期限です。
  ///
  /// ロビーの状態通知ではエポックミリ秒で送ります。
  DateTime? readyWaitDeadline;

  
  /// 単独で準備完了して待っている席の通信値です。
  ///
  /// 待機していなければ `null` です。
  String? readyWaitSeat;

  
  /// 開始済みの試合数です。
  ///
  /// 初期値は 0 で、試合開始時に 1 増え、無効試合時には 0 を下限に 1 減ります。
  int matchNumber = 0;

  
  
  /// 席も試合状態も持たないロビーを作り、[engine] をこのセッションに割り当てます。
  MatchSession({required this.sessionId, required this.engine});


  /// 両席に参加者の記録があるかどうか。
  ///
  /// 各端点が現在接続中かは検査しません。
  bool get hasTwoPlayers => a != null && b != null;

  
  /// 試合状態がなく、準備待ちになっているかどうか。
  bool get isLobby => state == null;

  
  /// 試合状態を保持したまま勝敗が確定しているかどうか。
  bool get isPostGame => state != null && state!.finished;

  
  /// 試合状態が存在し、まだ勝敗が確定していないかどうか。
  bool get isMatchRunning => state != null && !state!.finished;

  
}
