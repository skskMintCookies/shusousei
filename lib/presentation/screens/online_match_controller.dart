// 対戦画面の状態管理です。通信ポートから届く座席別の状態・ターン結果と、端末で進む手札選択・公開演出を分けて扱います。


import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import '../../protocol/protocol_types.dart';

import '../../application/ports/game_server_port.dart';
import '../../domain/entities/card.dart';
import '../../domain/value_objects/slot.dart';
import '../../domain/value_objects/slot_result.dart';
import '../../infrastructure/card_catalog/card_catalog_repository.dart';
import '../../infrastructure/nearby/protocol_messages.dart';
import '../../shared/time/countdown_handle.dart';
import 'online_match/online_match_animation_constants.dart';

/// 対戦状態の再描画とは別に、画面に一度だけ依頼する通知・遷移の種類です。
enum OnlineMatchUiEventType {
  /// メッセージを画面下部に通知します。
  snackBar,
  /// 現在の対戦を離れ、合言葉入力へ戻ります。
  navigateHome,
  /// 対戦の接続を引き継いでロビーを開き直します。
  navigateLobby,
}


/// 画面側で実行する操作と、その操作に必要な追加データです。
class OnlineMatchUiEvent {
  /// 画面が実行する通知または遷移の種類です。
  final OnlineMatchUiEventType type;
  /// 通知に表示する本文です。
  ///
  /// 画面遷移のイベントでは `null` です。
  final String? message;
  /// ロビーに引き継ぐ座席別の状態です。
  ///
  /// 渡す状態がない場合は `null` です。
  final Map<String, dynamic>? lobbyState;

  const OnlineMatchUiEvent._(this.type, {this.message, this.lobbyState});

  /// 利用者に [message] を表示するイベントを作ります。
  factory OnlineMatchUiEvent.snackBar(String message) {
    return OnlineMatchUiEvent._(OnlineMatchUiEventType.snackBar, message: message);
  }

  /// 合言葉入力へ戻ることを画面に依頼します。
  factory OnlineMatchUiEvent.navigateHome() {
    return const OnlineMatchUiEvent._(OnlineMatchUiEventType.navigateHome);
  }

  /// 現在の接続と [lobbyState] を使ったロビーの再表示を画面に依頼します。
  factory OnlineMatchUiEvent.navigateLobby({Map<String, dynamic>? lobbyState}) {
    return OnlineMatchUiEvent._(OnlineMatchUiEventType.navigateLobby, lobbyState: lobbyState);
  }
}


/// 一試合の受信状態を保持し、自席の入力・期限表示・両者のカード公開を調停するコントローラーです。
///
/// 勝敗とダメージはホストの対戦サーバーが決定します。このクラスは受信した値を自席から見た
/// 表示へ変換し、盤面の更新は [ChangeNotifier]、画面遷移と通知は [uiEvents] で伝えます。
class OnlineMatchController extends ChangeNotifier {
  
  /// ロビーから引き継ぐ要求の送信先とサーバー通知の受信元です。
  final GameServerPort _ws;

  
  /// サーバーが自分に割り当てた座席です。
  ///
  /// 通信の `A` または `B` を自席・相手席に読み替える基準です。
  final String seat;

  
  /// ロビーと対戦画面で共有するルーム識別子です。
  ///
  /// 盤面背景のシードにも使います。
  final String sessionId;

  
  /// 状態通知から有効な自席名を取得できないときに使う入力時の表示名です。
  final String name;

  
  
  
  
  /// 自席の最新の表示名です。
  ///
  /// 空白以外の名前が通知されていなければ [name] です。
  String get myDisplayName {
    final st = _state;
    if (st is Map<String, dynamic>) {
      final players = st['players'];
      if (players is Map) {
        final me = players[seat];
        if (me is Map) {
          final n = me['name'];
          if (n is String && n.trim().isNotEmpty) return n;
        }
      }
    }
    return name;
  }

  
  
  
  /// 対戦相手の最新の表示名です。
  ///
  /// 空白以外の名前が通知されていなければ `ENEMY` です。
  String get opponentDisplayName {
    final oppSeat = seat == 'A' ? 'B' : 'A';
    final st = _state;
    if (st is Map<String, dynamic>) {
      final players = st['players'];
      if (players is Map) {
        final opp = players[oppSeat];
        if (opp is Map) {
          final n = opp['name'];
          if (n is String && n.trim().isNotEmpty) return n;
        }
      }
    }
    return 'ENEMY';
  }

  
  final StreamController<OnlineMatchUiEvent> _uiEvents = StreamController.broadcast();
  /// 画面が購読する通知・遷移のストリームです。
  ///
  /// 過去のイベントは再送しません。
  Stream<OnlineMatchUiEvent> get uiEvents => _uiEvents.stream;

  
  
  
  
  /// 接続の終了を要求し、完了を待たずに合言葉入力への遷移を一度だけ通知します。
  void exitToPassphraseInput() {
    if (_navigating) return;
    _navigating = true;
    unawaited(_ws.close());
    _emit(OnlineMatchUiEvent.navigateHome());
  }

  
  Map<String, dynamic>? _state;
  /// サーバーから受け取った自席向けの状態です。
  ///
  /// 初期状態も受信もなければ `null` です。
  Map<String, dynamic>? get state => _state;

  List<String> _uiMyHand = const <String>[];
  /// 現在表示する自分の手札のカード ID です。
  ///
  /// ターン更新を保留している間は公開中の手札を維持します。
  UnmodifiableListView<String> get myHandUi => UnmodifiableListView(_uiMyHand);

  
  
  /// [seatWire] の演出用ライフです。
  ///
  /// `A` と `B` 以外の席、または初期値未取得なら `null` です。
  int? displayLifeForSeat(String seatWire) {
    if (seatWire == 'A') return _displayLifeA;
    if (seatWire == 'B') return _displayLifeB;
    return null;
  }

  
  
  
  /// A 席で現在表示しているライフです。
  ///
  /// 確定値を受信しても公開中は一段ずつ更新します。
  int? _displayLifeA;
  /// B 席で現在表示しているライフです。
  ///
  /// 初回の状態反映までは `null` です。
  int? _displayLifeB;

  
  /// 公開中に状態通知で受け取り、表示への即時反映を保留した A 席のライフです。
  int? _pendingLifeA;
  /// 公開中に状態通知で受け取り、表示への即時反映を保留した B 席のライフです。
  int? _pendingLifeB;

  
  /// A 席の公開終了時のライフです。
  ///
  /// 最終ダメージから算出し、公開中の状態通知で上書きします。
  int? _revealTargetLifeA;
  /// B 席の公開終了時のライフです。
  ///
  /// 相手席が与えた最終ダメージを差し引きます。
  int? _revealTargetLifeB;

  
  final Map<String, CardEntity> _cards = <String, CardEntity>{};
  /// カード ID で表示情報を検索するカタログです。
  ///
  /// 読み込み前や取得失敗で項目がなければ空です。
  Map<String, CardEntity> get cards => _cards;

  
  String? _gameOverReason;
  /// 終了通知が理由付きならその文字列です。
  ///
  /// 未通知または理由のない通常終了では `null` です。
  String? get gameOverReason => _gameOverReason;

  
  bool _forfeitInFlight = false;
  /// 降参要求を開始し、試合終了通知または待機の打ち切りを待っているかどうかを示します。
  bool get forfeitInFlight => _forfeitInFlight;

  
  
  /// 降参への応答を待つ上限を管理し、終了通知または破棄時に解除するタイマーです。
  Timer? _forfeitAckTimeout;
  /// 進行中の降参要求に対応する完了通知です。
  ///
  /// 応答待ちでなければ `null` です。
  Completer<bool>? _forfeitAckCompleter;

  
  Map<String, dynamic>? _lastTurnResult;
  /// 公開対象となる直前のターン結果です。
  ///
  /// 選択画面に切り替えると `null` に戻します。
  Map<String, dynamic>? get lastTurnResult => _lastTurnResult;

  
  List<SlotResult>? _mySlotResults;
  /// 自席から見たスロットの勝敗を左・中央・右の順に格納します。
  ///
  /// 未受信や復号失敗では `null` です。
  List<SlotResult>? get mySlotResults => _mySlotResults;

  
  final Map<Slot, String?> _my = {Slot.left: null, Slot.mid: null, Slot.right: null};
  final Map<Slot, String?> _opp = {Slot.left: null, Slot.mid: null, Slot.right: null};

  /// 左・中央・右の自分の配置です。
  ///
  /// 選択中は下書き、結果受信後はサーバーが解決に使ったカード ID を示します。`null` は未配置です。
  Map<Slot, String?> get mySlots => Map.unmodifiable(_my);
  /// 結果で通知された相手の配置です。
  ///
  /// ID がまだ不明なスロットは `null` で、配置の有無とは区別します。
  Map<Slot, String?> get oppSlots => Map.unmodifiable(_opp);

  String? _selectedHandCardId;
  /// タップで配置先を待っているか、ドラッグ中の手札の ID です。
  ///
  /// 選択がなければ `null` です。
  String? get selectedHandCardId => _selectedHandCardId;

  
  bool _navigating = false;
  /// 対戦から離れる画面イベントをすでに要求したかどうかを示します。
  bool get navigating => _navigating;

  
  /// 接続済みポートのメッセージ購読です。
  ///
  /// 受信を開始する前と破棄後は `null` です。
  StreamSubscription? _sub;

  /// 試合終了・画面遷移・ほかの降参要求のいずれも検出していないかどうかを示します。
  bool get canForfeit {
    final st = _state;
    final finished = st != null && st['finished'] == true;
    if (finished) return false;
    if (_navigating) return false;
    if (_forfeitInFlight) return false;
    return true;
  }

  
  /// 画面破棄時に接続を閉じるかどうかを示します。
  ///
  /// [handoffSocket] でロビーへ渡すと `false` になります。
  bool _closeSocketOnDispose = true;

  

  /// 受信したターン期限から画面に表示する残り秒数を刻むタイマーです。
  CountdownHandle? _turnCountdown;
  int _turnRemainingSec = 0;
  /// 期限までの残り秒数です。
  ///
  /// 切り上げて表示し、期限なし・終了・期限到達では 0 です。
  int get turnRemainingSec => _turnRemainingSec;
  int? _turnExpiresAtMs;
  /// 選択期限の Unix エポックからのミリ秒数です。
  ///
  /// 終了時や公開の同期待ちなど、期限を表示しない間は `null` です。
  int? get turnExpiresAtMs => _turnExpiresAtMs;
  
  /// 期限と同時に受信したサーバーの現在時刻（Unix エポックからのミリ秒数）です。
  int? _serverNowAtLastStateMs;
  /// サーバー時刻を受け取った端末側の時刻です。
  ///
  /// 受信後の経過時間を計る基準です。
  DateTime? _localReceivedAtForServerNow;

  /// 最後のサーバー時刻に端末での経過ミリ秒を加え、基準がそろっていなければ端末時刻を返します。
  int _estimatedServerNowMs() {
    final base = _serverNowAtLastStateMs;
    final receivedAt = _localReceivedAtForServerNow;
    if (base == null || receivedAt == null) {
      return CountdownHandle.localNowMs();
    }
    return base + DateTime.now().difference(receivedAt).inMilliseconds;
  }

  
  /// 初期値は `false` です。
  ///
  /// 現在の実装は、終了判定にこのフィールドを使いません。
  bool _prevFinished = false;
  /// 現在の実装では値の設定・参照はなく、試合番号による状態遷移には使いません。
  int? _prevMatchNumber;

  
  bool _uiFinished = false;
  /// サーバー上の終了後、画面を手札から試合結果に切り替えてよいかどうかを示します。
  bool get uiFinished => _uiFinished;
  /// 終了状態受信後、公開演出の完了を待ち続けず結果画面に切り替えるためのタイマーです。
  Timer? _uiFinishedFallbackTimer;

  /// 終了状態で、理由付きの終了か、ターン結果の全スロットを公開し終えたかを判定します。
  bool _shouldUiFinishNow() {
    final st = _state;
    if (st == null) return false;
    if (st['finished'] != true) return false;

    
    if (_gameOverReason != null) return true;

    
    if (_lastTurnResult == null) return false;
    if (_isRevealing) return false;
    if (_revealedSlots.length < Slot.values.length) return false;

    return true;
  }

  /// サーバーの終了状態に合わせて [uiFinished] を更新します。
  ///
  /// 未終了なら待機を解除します。終了状態でも公開を待つ場合は 6 秒のタイマーを設定し、
  /// 満了時点でも終了済みなら表示を切り替えます。[notify] は即時反映時のリスナー通知を指定します。
  void _syncUiFinishedGate({bool notify = false}) {
    final st = _state;
    final finished = st != null && st['finished'] == true;

    if (!finished) {
      if (_uiFinished) {
        _uiFinished = false;
        if (notify) _notify();
      }
      _uiFinishedFallbackTimer?.cancel();
      _uiFinishedFallbackTimer = null;
      return;
    }

    if (_uiFinished) return;

    if (_shouldUiFinishNow()) {
      _uiFinished = true;
      _uiFinishedFallbackTimer?.cancel();
      _uiFinishedFallbackTimer = null;
      if (notify) _notify();
      return;
    }

    
    _uiFinishedFallbackTimer ??= Timer(const Duration(seconds: 6), () {
      if (_disposed) return;
      final st2 = _state;
      if (st2 == null || st2['finished'] != true) return;
      if (_uiFinished) return;
      _uiFinished = true;
      _notify();
    });
  }

  
  /// 表示側が受け入れたターン番号です。
  ///
  /// 最初の状態処理前は `null` です。
  int? _prevTurn;
  /// 直前の結果を公開中のため、手札と盤面の切り替えを保留しているターン番号です。
  int? _pendingTurnAdvance;

  
  bool _isRevealing = false;
  /// カットインからスロット公開の終了まで、選択より結果演出を優先しているかどうかを示します。
  bool get isRevealing => _isRevealing;

  
  
  
  bool _isCutIn = false;
  /// 公開前のカットインを表示するかどうかを示します。
  ///
  /// カードの反転中は `false` です。
  bool get isCutIn => _isCutIn;
  final Set<Slot> _resultBadgeVisible = <Slot>{};
  /// 勝敗バッジを表示するスロットです。
  ///
  /// 該当する反転の完了を受けて追加します。
  Set<Slot> get resultBadgeVisible => Set.unmodifiable(_resultBadgeVisible);
  final Set<Slot> _revealedSlots = <Slot>{};
  /// 現在のターン結果のうち、反転を終えて表向きのまま表示するスロットです。
  Set<Slot> get revealedSlots => Set.unmodifiable(_revealedSlots);
  Slot? _activeRevealSlot;
  /// 現在反転の完了を待っているスロットです。
  ///
  /// 反転中でなければ `null` です。
  Slot? get activeRevealSlot => _activeRevealSlot;
  int _revealSeq = 0;
  /// スロットの反転を始めるたびに増える番号です。
  ///
  /// 盤面から返る完了通知を対応付けます。
  int get revealSeq => _revealSeq;
  /// 一連の公開処理を識別する番号です。
  ///
  /// 新しい公開の開始やターン切り替えで古い通知と区別します。
  int get revealFlowId => _revealFlowId;
  int _revealFlowId = 0;

  
  /// 現在の反転終了または待機解除を伝える通知です。
  ///
  /// 対応するスロット・反転番号・公開番号を併せて記録します。
  Completer<void>? _flipWaitCompleter;
  Slot? _flipWaitSlot;
  int? _flipWaitSeq;
  int? _flipWaitFlow;

  
  final Set<Slot> _playingOutcomeSlots = <Slot>{};
  /// 反転後の勝敗演出を開始してから、演出の停止処理までのスロットの集合です。
  Set<Slot> get playingOutcomeSlots => Set.unmodifiable(_playingOutcomeSlots);
  final Map<Slot, int> _outcomeAnimSeqBySlot = <Slot, int>{};
  /// 各スロットの勝敗演出の開始番号です。
  ///
  /// 盤面が演出の再生開始を識別します。
  Map<Slot, int> get outcomeAnimSeqBySlot => Map.unmodifiable(_outcomeAnimSeqBySlot);

  /// 破棄後にリスナーへの通知や遅延実行中の公開処理を進めないためのフラグです。
  bool _disposed = false;

  /// [ws] とロビーからの [initialState] を受け取り、両席の表示ライフと自分の手札を初期化します。
  ///
  /// 生成だけでは通信を購読しません。画面が [uiEvents] を購読した後に [start] を呼びます。
  OnlineMatchController({
    required GameServerPort ws,
    required this.seat,
    required this.sessionId,
    required this.name,
    Map<String, dynamic>? initialState,
  }) : _ws = ws {
    _state = initialState;
    if (initialState != null) {
      _syncDisplayLifeFromState(payload: initialState, notify: false);
      _syncUiHandFromState(payload: initialState, notify: false);
    }
  }

  
  /// 公開中、結果保持中、状態未受信、試合終了済み、またはターン期限がないときに配置操作を禁止します。
  ///
  /// 自席が提出済みかを示すサーバーの `submitted` とは別の判定です。
  bool get selectionLocked {
    if (_isRevealing) return true;
    if (_lastTurnResult != null) return true;
    final st = _state;
    if (st == null) return true;
    if (st['finished'] == true) return true;
    if (st['turnExpiresAt'] == null) return true;
    return false;
  }

  /// 同じターンの公開完了を二重送信しないため、最後に送信を試みたターン番号です。
  int? _lastRevealDoneTurnSent;

  /// 未終了で最新状態のターン番号が 0 以外なら、その番号で公開完了の送信を一度だけ試みます。
  ///
  /// サーバーは解決後のターン番号で両席の完了を待つため、直前の結果の `turnNumber` は送りません。
  void _sendRevealDoneIfNeeded() {
    final st = _state;
    if (st == null) return;
    if (st['finished'] == true) return;
    final turn = st['turn'] as int?;
    if (turn == null || turn == 0) return;
    if (_lastRevealDoneTurnSent == turn) return;
    _lastRevealDoneTurnSent = turn;
    try {
      _ws.send(RevealDoneRequest(turn: turn));
    } catch (_) {
    }
  }

  
  /// カタログの読み込み待ちを終えてからメッセージを購読し、初期状態のターン期限を反映します。
  Future<void> start() async {
    await _loadCards();
    _subscribe();
    _syncTurnWaitFromState();
  }

  
  /// 同じ接続を使うロビーへの引き継ぎに備え、破棄時の自動切断を外してポートを返します。
  GameServerPort handoffSocket() {
    _closeSocketOnDispose = false;
    return _ws;
  }

  
  
  
  /// 配置済みの [id] をタップするとスロットを空けて下書きを送り、未配置なら手札の選択を切り替えます。
  void onTapHandCard(String id) {
    if (selectionLocked) return;

    
    for (final slot in Slot.values) {
      if (_my[slot] == id) {
        _my[slot] = null;
        if (_selectedHandCardId == id) _selectedHandCardId = null;
        _sendDraft();
        _notify();
        return;
      }
    }

    _selectedHandCardId = (_selectedHandCardId == id) ? null : id;
    _notify();
  }

  /// ドラッグ開始・終了時の選択を [id] に合わせます。
  ///
  /// `null` は選択解除で、配置の送信は行いません。
  void setSelectedHandCardId(String? id) {
    if (_selectedHandCardId == id) return;
    _selectedHandCardId = id;
    _notify();
  }

  
  /// 編集可能な [slot] のカードを外し、空いた位置を含む下書きを送信します。
  void clearMySlot(Slot slot) {
    if (selectionLocked) return;
    if (_my[slot] == null) return;
    _my[slot] = null;
    _sendDraft();
    _notify();
  }

  
  /// 編集可能な [slot] に [id] を置き、手札の選択を解除して下書きを送信します。
  void setMySlot(Slot slot, String id) {
    if (selectionLocked) return;
    _my[slot] = id;
    _selectedHandCardId = null;
    _sendDraft();
    _notify();
  }

  
  /// ターン番号と三つの配置を確認して確定要求を送ります。
  ///
  /// 状態未受信なら何もせず、編集禁止・ターン不明・未配置なら通知を出します。
  /// 送信だけでは提出済みとせず、提出表示はサーバーの状態通知に従います。
  void submit() {
    final s = _state;
    if (s == null) return;

    if (selectionLocked) {
      _emit(OnlineMatchUiEvent.snackBar('相手の演出待ちです'));
      return;
    }

    final turn = s['turn'] as int?;
    if (turn == null || turn == 0) {
      _emit(OnlineMatchUiEvent.snackBar('ターン情報が取得できませんでした'));
      return;
    }

    final left = _my[Slot.left];
    final mid = _my[Slot.mid];
    final right = _my[Slot.right];
    if (left == null || mid == null || right == null) {
      _emit(OnlineMatchUiEvent.snackBar('カードを3枚選択してください'));
      return;
    }
    _ws.send(SubmitMoveRequest(turn: turn, left: left, mid: mid, right: right));
  }

  
  
  
  
  
  
  
  
  /// 降参を要求し、応答待ちの間に試合終了通知を受け取ると `true` を返します。
  ///
  /// 破棄済み・試合終了済み・要求中なら送らず `false` を返します。送信時の同期例外、
  /// 破棄、8 秒の応答待ちの期限切れでも `false` を返します。[GameServerPort.send] の完了は待たず、
  /// 終了理由が降参かどうかは照合しません。
  Future<bool> requestForfeit() async {
    if (_disposed) return false;

    final st = _state;
    if (st != null && st['finished'] == true) {
      _emit(OnlineMatchUiEvent.snackBar('すでに試合は終了しています'));
      return false;
    }

    if (_forfeitInFlight) return false;

    _forfeitInFlight = true;
    _notify();

    
    _forfeitAckTimeout?.cancel();
    _forfeitAckTimeout = null;
    _forfeitAckCompleter = Completer<bool>();

    
    _forfeitAckTimeout = Timer(const Duration(seconds: 8), () {
      if (_disposed) return;
      final c = _forfeitAckCompleter;
      if (c == null || c.isCompleted) return;

      _forfeitAckCompleter = null;
      _forfeitAckTimeout?.cancel();
      _forfeitAckTimeout = null;

      _forfeitInFlight = false;
      _notify();
      _emit(OnlineMatchUiEvent.snackBar('降参に失敗しました。通信状態を確認してください'));
      c.complete(false);
    });

    try {
      
      _ws.send(const ForfeitRequest());
    } catch (_) {
      _forfeitAckTimeout?.cancel();
      _forfeitAckTimeout = null;
      final c = _forfeitAckCompleter;
      _forfeitAckCompleter = null;
      if (!_disposed) {
        _forfeitInFlight = false;
        _notify();
      }
      _emit(OnlineMatchUiEvent.snackBar('降参に失敗しました。通信状態を確認してください'));
      c?.complete(false);
      return false;
    }

    
    final ok = await _forfeitAckCompleter!.future;
    return ok;
  }

  

  /// 画面イベントのストリームが開いていて、破棄前であれば [e] を配信します。
  void _emit(OnlineMatchUiEvent e) {
    if (_disposed) return;
    if (_uiEvents.isClosed) return;
    _uiEvents.add(e);
  }

  /// 破棄前に限り、表示状態を購読するリスナーに通知します。
  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  /// 演出用ライフが負にならないよう、[v] の下限を 0 とします。
  int _clampLife(int v) => v < 0 ? 0 : v;

  /// [st] の `players` から [seatWire] のライフを整数として読みます。
  ///
  /// 数値は整数化し、そのほかは文字列から整数化を試みます。席や値がない場合と変換不能時は `null` です。
  int? _readLifeFromState(Map<String, dynamic> st, String seatWire) {
    final players = st['players'];
    if (players is! Map) return null;
    final p = players[seatWire];
    if (p is! Map) return null;
    final life = p['life'];
    if (life is int) return life;
    if (life is num) return life.toInt();
    if (life == null) return null;
    return int.tryParse(life.toString());
  }

  /// [payload] に両席のライフがそろったら、現在の公開段階に合わせて反映します。
  ///
  /// 初回は即座に表示を初期化します。その後は公開中なら最終表示値として保留し、
  /// それ以外なら表示に反映します。[notify] は即座に反映したときの再描画を指定します。
  void _syncDisplayLifeFromState({required Map<String, dynamic> payload, required bool notify}) {
    final a0 = _readLifeFromState(payload, 'A');
    final b0 = _readLifeFromState(payload, 'B');
    if (a0 == null || b0 == null) return;
    final a = _clampLife(a0);
    final b = _clampLife(b0);

    if (_displayLifeA == null || _displayLifeB == null) {
      
      _displayLifeA = a;
      _displayLifeB = b;
      _pendingLifeA = null;
      _pendingLifeB = null;
      if (notify) _notify();
      return;
    }

    if (_isRevealing) {
      
      _pendingLifeA = a;
      _pendingLifeB = b;
      
      _revealTargetLifeA = a;
      _revealTargetLifeB = b;
      return;
    }

    
    _displayLifeA = a;
    _displayLifeB = b;
    _pendingLifeA = null;
    _pendingLifeB = null;
    if (notify) _notify();
  }

  /// [st] に含まれる自席の手札をカード ID のリストへ変換します。
  ///
  /// 空の手札は空リスト、席や手札を読めない場合は `null` として区別します。
  List<String>? _tryReadMyHandFromState(Map<String, dynamic> st) {
    final players = st['players'];
    if (players is! Map) return null;
    final p = players[seat];
    if (p is! Map) return null;
    final raw = p['hand'];
    if (raw is! List) return null;
    return raw.map((e) => e.toString()).toList(growable: false);
  }

  /// [payload] の手札を読み取れた場合だけ表示用の手札を差し替えます。
  void _syncUiHandFromState({required Map<String, dynamic> payload, required bool notify}) {
    final next = _tryReadMyHandFromState(payload);
    if (next == null) return;
    _uiMyHand = next;
    if (notify) _notify();
  }

  /// 公開前の表示ライフから相手が与えた最終ダメージを引き、両席の演出の着地点を求めます。
  ///
  /// ライフの初期値が片方でもなければ更新しません。数値でない最終ダメージは 0 として扱います。
  void _prepareRevealLifeTargetsFromTurnResult(Map<String, dynamic> payload) {
    
    final startA = _displayLifeA;
    final startB = _displayLifeB;
    if (startA == null || startB == null) return;

    final fdA = (payload['finalDamageA'] is num) ? (payload['finalDamageA'] as num).toInt() : 0;
    final fdB = (payload['finalDamageB'] is num) ? (payload['finalDamageB'] as num).toInt() : 0;

    _revealTargetLifeA = _clampLife(startA - fdB);
    _revealTargetLifeB = _clampLife(startB - fdA);
  }

  /// 勝敗配列を読むため、[slot] を左・中央・右の並びの添字に変換します。
  int _slotIndex(Slot slot) {
    switch (slot) {
      case Slot.left:
        return 0;
      case Slot.mid:
        return 1;
      case Slot.right:
        return 2;
    }
  }

  /// スロット公開時、負けた側の表示ライフだけを 1 減らします。
  ///
  /// これは演出の中間値で、効果込みのダメージを再計算する処理ではありません。
  void _applyBaseLifeDeltaForSlot(Slot slot) {
    final res = _mySlotResults;
    if (res == null) return;
    final idx = _slotIndex(slot);
    if (idx < 0 || idx >= res.length) return;

    final r = res[idx];
    
    
    if (r == SlotResult.win) {
      if (seat == 'A') {
        _displayLifeB = _clampLife((_displayLifeB ?? 0) - 1);
      } else {
        _displayLifeA = _clampLife((_displayLifeA ?? 0) - 1);
      }
    } else if (r == SlotResult.lose) {
      if (seat == 'A') {
        _displayLifeA = _clampLife((_displayLifeA ?? 0) - 1);
      } else {
        _displayLifeB = _clampLife((_displayLifeB ?? 0) - 1);
      }
    }
  }

  /// 公開終了時の目標値を優先し、なければ保留中の受信値を表示ライフに反映します。
  void _applyFinalLifeTargetsIfAvailable() {
    final a = _revealTargetLifeA ?? _pendingLifeA;
    final b = _revealTargetLifeB ?? _pendingLifeB;
    if (a != null) _displayLifeA = _clampLife(a);
    if (b != null) _displayLifeB = _clampLife(b);
    _pendingLifeA = null;
    _pendingLifeB = null;
  }

  /// ターンの終了または切り替え時に、公開用に保持したライフの目標値を手放します。
  void _clearRevealLifeTracking() {
    _revealTargetLifeA = null;
    _revealTargetLifeB = null;
  }

  /// 共有カタログを待ち、カードを ID で参照できる形にします。
  ///
  /// 失敗はここで捕捉し、カタログを補完せず画面に変更を通知します。
  Future<void> _loadCards() async {
    try {
      final list = await CardCatalogRepository.instance.waitUntilLoaded();
      if (_disposed) return;
      _cards
        ..clear()
        ..addEntries(list.map((c) => MapEntry(c.id, c)));
      _notify();
    } catch (_) {
      
      if (_disposed) return;
      _notify();
    }
  }

  /// 既存の購読を解除してサーバー通知を受け取り、受信終了・受信エラーは同じ退出処理に渡します。
  void _subscribe() {
    _sub?.cancel();
    _sub = _ws.messages.listen(_onMsg, onDone: _onSocketDone, onError: (Object e, StackTrace st) {
      _onSocketDone();
    });
  }

  
  /// 接続のメッセージが終了した場合、破棄・遷移済みでなければ入力画面への退出を要求します。
  void _onSocketDone() {
    if (_disposed) return;
    if (_navigating) return;
    exitToPassphraseInput();
  }


  
  /// [msg] の種別に応じ、座席別状態・ターン公開・試合終了・ロビー復帰・エラー通知を処理します。
  ///
  /// 通常の状態とターン結果は `payload` を、試合終了時の `finalState` と `reason` は
  /// メッセージ直下を読みます。状態通知のターン 0 は無効試合と同じロビー復帰経路を通ります。
  void _onMsg(ServerMessage msg) {
    if (_disposed) return;

    final type = msg.type;

    if (type == OutgoingTypes.state) {
      final payload = msg.payload;
      final turn = (payload['turn'] as int?) ?? 0;
      if (turn == 0) {
        _handleNoContest(payload);
        return;
      }
      _state = payload;
      _syncDisplayLifeFromState(payload: payload, notify: false);
      // サーバーのターン更新が公開演出に先行する場合は、手札をここで差し替えず切り替え処理に任せます。
      if (_prevTurn == null || turn == _prevTurn) {
        _syncUiHandFromState(payload: payload, notify: false);
      }
      if (payload['finished'] != true) _gameOverReason = null;
      _notify();

      _resetIfTurnAdvanced();
      _syncTurnWaitFromState();
      _syncUiFinishedGate(notify: true);
    } else if (type == OutgoingTypes.turnResult) {
      final payload = msg.payload;

      final aMove = (payload['aMove'] is Map)
          ? (payload['aMove'] as Map).cast<String, dynamic>()
          : <String, dynamic>{};
      final bMove = (payload['bMove'] is Map)
          ? (payload['bMove'] as Map).cast<String, dynamic>()
          : <String, dynamic>{};

      final mySeat = seat;
      final myMove = (mySeat == 'A') ? aMove : bMove;
      final oppMove = (mySeat == 'A') ? bMove : aMove;

      // サーバーは勝敗を列挙値の添字で送ります。解釈できない要素が一つでもあれば結果配列は採用しません。
      // ホストの列挙値の添字をクライアントの列挙値に戻します。一項目でも変換に失敗した場合は列全体を未取得として扱います。
      List<SlotResult>? toRes(dynamic raw) {
        if (raw is! List) return null;
        try {
          return raw.map((e) => SlotResult.values[(e as num).toInt()]).toList().cast<SlotResult>();
        } catch (_) {
          return null;
        }
      }

      final aRes = toRes(payload['aSlotResults']);
      final bRes = toRes(payload['bSlotResults']);
      final myRes = (seat == 'A') ? aRes : bRes;

      _lastTurnResult = payload;
      _mySlotResults = myRes;
      
      _prepareRevealLifeTargetsFromTurnResult(payload);
      _my[Slot.left] = myMove['left'] as String?;
      _my[Slot.mid] = myMove['mid'] as String?;
      _my[Slot.right] = myMove['right'] as String?;
      _opp[Slot.left] = oppMove['left'] as String?;
      _opp[Slot.mid] = oppMove['mid'] as String?;
      _opp[Slot.right] = oppMove['right'] as String?;

      _resultBadgeVisible.clear();
      _revealedSlots.clear();
      _activeRevealSlot = null;

      
      _prepareRevealLifeTargetsFromTurnResult(payload);

      _notify();
      
      _startTurnResultRevealSequence(withCutIn: true);
    } else if (type == OutgoingTypes.gameOver) {
      _pendingTurnAdvance = null;
      
      
      // 降参の待機中は、終了理由を問わず game_over の受信を完了として扱います。
      final c = _forfeitAckCompleter;
      if (c != null && !c.isCompleted) {
        _forfeitAckCompleter = null;
        _forfeitAckTimeout?.cancel();
        _forfeitAckTimeout = null;
        if (!_disposed) {
          _forfeitInFlight = false;
        }
        c.complete(true);
      }

      final fs = msg.raw['finalState'];
      _state = (fs is Map) ? fs.cast<String, dynamic>() : <String, dynamic>{};
      if (_state != null) {
        _syncDisplayLifeFromState(payload: _state!, notify: false);
      }
      _gameOverReason = msg.raw['reason'] as String?;
      _notify();
      _syncTurnWaitFromState();
      _syncUiFinishedGate(notify: true);
    } else if (type == OutgoingTypes.noContest) {
      _handleNoContest(msg.payload);
    } else if (type == OutgoingTypes.error) {
      final message = (msg.payload['message'] ?? '').toString();
      _emit(OnlineMatchUiEvent.snackBar('エラー: $message'));

      if (message.startsWith('room expired')) {
        unawaited(_ws.close());
        if (_navigating) return;
        _navigating = true;
        _emit(OnlineMatchUiEvent.navigateHome());
      }
    }
  }

  
  /// 対戦画面を離れる通知と、[lobbyState] を持つロビーへの遷移要求を一度だけ送ります。
  void _handleNoContest(Map<String, dynamic>? lobbyState) {
    if (_navigating) return;
    _navigating = true;
    _emit(OnlineMatchUiEvent.snackBar('無効試合：ルームに戻ります'));
    _emit(OnlineMatchUiEvent.navigateLobby(lobbyState: lobbyState));
  }

  

  
  /// 期限とサーバー時刻があるとき、残り秒数の表示を 200 ミリ秒周期で更新判定します。
  ///
  /// 試合終了またはいずれかの時刻がない場合はカウントを止めます。期限到達時のゲーム処理は行いません。
  void _syncTurnWaitFromState() {
    final st = _state;
    if (st == null) return;

    final finished = st['finished'] == true;
    if (finished) {
      _turnCountdown?.stop();
      _turnRemainingSec = 0;
      _turnExpiresAtMs = null;
      _notify();
      return;
    }

    final expiresAtMs = st['turnExpiresAt'] as int?;
    final serverNowMs = st['serverNow'] as int?;
    if (expiresAtMs == null || serverNowMs == null) {
      
      final had = _turnRemainingSec != 0 || _turnExpiresAtMs != null;
      _turnCountdown?.stop();
      _turnRemainingSec = 0;
      _turnExpiresAtMs = null;
      if (had) _notify();
      return;
    }

    _turnExpiresAtMs = expiresAtMs;
    _serverNowAtLastStateMs = serverNowMs;
    _localReceivedAtForServerNow = DateTime.now();

    _turnCountdown ??= CountdownHandle(
      nowMs: _estimatedServerNowMs,
      period: const Duration(milliseconds: 200),
    );

    _turnCountdown!.sync(
      expiresAtMs: expiresAtMs,
      onChanged: (sec) {
        if (_disposed) return;
        if (_turnRemainingSec == sec) return;
        _turnRemainingSec = sec;
        _notify();
      },
    );
  }


  

  
  /// 状態のターンが変われば手札・配置・公開状態を初期化し、公開中や結果保持中なら変更を保留します。
  void _resetIfTurnAdvanced() {
    final t = (_state?['turn'] as int?) ?? 0;
    if (_prevTurn == null) {
      _prevTurn = t;
      final st = _state;
      if (st != null) {
        _syncUiHandFromState(payload: st, notify: false);
      }
      return;
    }
    if (t != _prevTurn) {
      if (_isRevealing || _lastTurnResult != null) {
        _pendingTurnAdvance ??= t;
        return;
      }

      _prevTurn = t;
      final st = _state;
      if (st != null) {
        _syncUiHandFromState(payload: st, notify: false);
      }
      _my[Slot.left] = null;
      _my[Slot.mid] = null;
      _my[Slot.right] = null;
      _opp[Slot.left] = null;
      _opp[Slot.mid] = null;
      _opp[Slot.right] = null;
      _isRevealing = false;
      _isCutIn = false;
      _lastTurnResult = null;
      _mySlotResults = null;
      _uiFinished = false;
      _uiFinishedFallbackTimer?.cancel();
      _uiFinishedFallbackTimer = null;
      _resultBadgeVisible.clear();
      _revealedSlots.clear();
      _activeRevealSlot = null;
      _playingOutcomeSlots.clear();
      _outcomeAnimSeqBySlot.clear();
      _pendingLifeA = null;
      _pendingLifeB = null;
      _clearRevealLifeTracking();
      _cancelFlipWait();
      _revealFlowId += 1;
      _notify();
    }
  }

  
  /// 保留したターンを公開終了後に受け入れ、試合が続くときだけ新しい手札と空の盤面に切り替えます。
  void _applyPendingTurnAdvanceIfAny() {
    final pending = _pendingTurnAdvance;
    if (pending == null) return;
    _pendingTurnAdvance = null;
    _prevTurn = pending;

    final finished = (_state?['finished'] == true) || _gameOverReason != null;
    if (finished) return;


    final st = _state;
    if (st != null) {
      _syncUiHandFromState(payload: st, notify: false);
    }

    _my[Slot.left] = null;
    _my[Slot.mid] = null;
    _my[Slot.right] = null;
    _opp[Slot.left] = null;
    _opp[Slot.mid] = null;
    _opp[Slot.right] = null;
    _isCutIn = false;
    _lastTurnResult = null;
    _mySlotResults = null;
    _isCutIn = false;
    _uiFinished = false;
    _uiFinishedFallbackTimer?.cancel();
    _uiFinishedFallbackTimer = null;
    _resultBadgeVisible.clear();
    _revealedSlots.clear();
    _activeRevealSlot = null;
    _isCutIn = false;
    _playingOutcomeSlots.clear();
    _outcomeAnimSeqBySlot.clear();
    _pendingLifeA = null;
    _pendingLifeB = null;
    _clearRevealLifeTracking();
    _cancelFlipWait();
    _revealFlowId += 1;
    _notify();
  }

  
  /// 編集中のターンと三つのスロットを下書きとして送信します。
  ///
  /// 未配置の位置は `null` のまま残します。
  void _sendDraft() {
    if (selectionLocked) return;
    final s = _state;
    if (s == null) return;
    final finished = s['finished'] == true;
    if (finished) return;
    final turn = s['turn'] as int?;
    if (turn == null || turn == 0) return;

    _ws.send(
      DraftMoveRequest(
        turn: turn,
        left: _my[Slot.left],
        mid: _my[Slot.mid],
        right: _my[Slot.right],
      ),
    );
  }

  
  /// 以前の反転待ちを解除し、新しい公開番号で、カットイン付きまたは直接のスロット公開を開始します。
  void _startTurnResultRevealSequence({bool withCutIn = false}) {
    _cancelFlipWait();
    _revealFlowId += 1;
    final flow = _revealFlowId;

    _isRevealing = true;
    _isCutIn = withCutIn;
    _uiFinished = false;
    _resultBadgeVisible.clear();
    _revealedSlots.clear();
    _activeRevealSlot = null;
    _playingOutcomeSlots.clear();
    _outcomeAnimSeqBySlot.clear();
    _notify();

    if (withCutIn) {
      unawaited(_runCutInThenTurnResultReveal(flow));
    } else {
      unawaited(_runTurnResultReveal(flow));
    }
  }

  
  /// カットイン前の待ち・表示・フェードアウトの順に待ち、同じ [flow] が有効ならカード公開に進みます。
  Future<void> _runCutInThenTurnResultReveal(int flow) async {
    
    await Future.delayed(kTurnRevealCutInPreDelay);
    if (_disposed || flow != _revealFlowId) return;

    
    await Future.delayed(kTurnRevealCutInDuration);
    if (_disposed || flow != _revealFlowId) return;

    _isCutIn = false;
    _notify();

    
    await Future.delayed(kTurnRevealCutInFadeOutDelay);
    if (_disposed || flow != _revealFlowId) return;

    await _runTurnResultReveal(flow);
  }

  
  
  /// [flow] 内の [slot] と反転番号 [seq] を登録し、その反転の通知だけを待ちます。
  void _beginFlipWait(Slot slot, int seq, int flow) {
    _cancelFlipWait();
    _flipWaitSlot = slot;
    _flipWaitSeq = seq;
    _flipWaitFlow = flow;
    _flipWaitCompleter = Completer<void>();
  }

  
  
  
  /// [flow]、[slot]、[seq] が一致する反転を待ち、終了時に同じ待機情報だけを破棄します。
  ///
  /// [kFlipWaitTimeout] 以内に通知または解除がなければ [TimeoutException] が呼び出し元へ伝わります。
  /// 時間切れを反転成功として次のスロットに進める処理はありません。
  Future<void> _awaitFlipWait(int flow, Slot slot, int seq) async {
    final c = _flipWaitCompleter;
    if (c == null) return;
    if (_flipWaitFlow != flow || _flipWaitSlot != slot || _flipWaitSeq != seq) return;

    try {
      await c.future.timeout(kFlipWaitTimeout);
    } finally {
      if (_flipWaitFlow == flow && _flipWaitSlot == slot && _flipWaitSeq == seq) {
        _clearFlipWait();
      }
    }
  }

  
  /// 盤面の反転完了を受け取り、現在待機中の [slot] と [seq] に合う最初の通知で待機を解きます。
  void onFlipCompleted(Slot slot, int seq) {
    if (!_isRevealing) return;
    final c = _flipWaitCompleter;
    if (c == null) return;
    if (_flipWaitFlow != _revealFlowId) return;
    if (_flipWaitSlot != slot) return;
    if (_flipWaitSeq != seq) return;
    if (!c.isCompleted) {
      c.complete();
    }
  }

  
  /// 反転の待機を識別する情報を取り除きます。
  ///
  /// 通知自体を完了させるのは [_cancelFlipWait] または [onFlipCompleted] です。
  void _clearFlipWait() {
    _flipWaitCompleter = null;
    _flipWaitSlot = null;
    _flipWaitSeq = null;
    _flipWaitFlow = null;
  }

  
  /// 反転の待機が残っていれば完了させ、次の演出に通知を持ち越さないよう参照を解除します。
  void _cancelFlipWait() {
    final c = _flipWaitCompleter;
    if (c != null && !c.isCompleted) {
      c.complete();
    }
    _clearFlipWait();
  }

  /// [flow] のスロットを左・右・中央の順で公開し、各反転後に勝敗バッジ・ライフ・個別演出を更新します。
  ///
  /// 全スロットの公開後に最終ライフと試合終了表示を反映し、未終了ならサーバーへ公開完了を通知します。
  /// その後、所定の表示時間を置いて、先に到着していた次ターンの手札と配置へ切り替えます。
  Future<void> _runTurnResultReveal(int flow) async {
    const gap = kTurnResultRevealGap;
    const order = <Slot>[Slot.left, Slot.right, Slot.mid];

    for (final slot in order) {
      if (_disposed || flow != _revealFlowId) {
        _cancelFlipWait();
        _applyFinalLifeTargetsIfAvailable();
        _clearRevealLifeTracking();
        return;
      }

      _activeRevealSlot = slot;
      _revealSeq += 1;
      final seq = _revealSeq;
      // 画面の再描画を通知する前に待機を登録し、盤面から返る反転完了をこのスロットに対応付けます。
      _beginFlipWait(slot, seq, flow);
      _notify();

      await _awaitFlipWait(flow, slot, seq);
      if (_disposed || flow != _revealFlowId) {
        _cancelFlipWait();
        _applyFinalLifeTargetsIfAvailable();
        _clearRevealLifeTracking();
        return;
      }

      _activeRevealSlot = null;
      _revealedSlots.add(slot);
      _resultBadgeVisible.add(slot);

      
      _applyBaseLifeDeltaForSlot(slot);
      // 最後に公開する中央で、スロット勝敗分だけの表示からカード効果込みの確定ライフに合わせます。
      if (slot == Slot.mid) {
        
        _applyFinalLifeTargetsIfAvailable();
      }

      _outcomeAnimSeqBySlot[slot] = (_outcomeAnimSeqBySlot[slot] ?? 0) + 1;
      _playingOutcomeSlots.add(slot);
      _notify();

      final outcomeSeq = _outcomeAnimSeqBySlot[slot] ?? 0;
      unawaited(_stopOutcomeAnimationAfter(slot, flow, outcomeSeq));

      await Future.delayed(gap);
    }

    if (_disposed || flow != _revealFlowId) return;
    
    _applyFinalLifeTargetsIfAvailable();
    _clearRevealLifeTracking();
    _isRevealing = false;
    _isCutIn = false;
    _activeRevealSlot = null;
    _cancelFlipWait();
    _notify();
    _syncUiFinishedGate(notify: true);

    _sendRevealDoneIfNeeded();

    await Future.delayed(kTurnResultRevealFinalizeDelay);
    if (_disposed || flow != _revealFlowId) return;
    _applyPendingTurnAdvanceIfAny();
  }

  /// 所定時間の後も [flow] と [expectedSeq] が有効なときだけ、[slot] の勝敗演出を停止扱いにします。
  Future<void> _stopOutcomeAnimationAfter(Slot slot, int flow, int expectedSeq) async {
    await Future.delayed(kOutcomeAnimationStopDelay);
    if (_disposed || flow != _revealFlowId) return;
    if ((_outcomeAnimSeqBySlot[slot] ?? 0) != expectedSeq) return;
    if (_playingOutcomeSlots.contains(slot)) {
      _playingOutcomeSlots.remove(slot);
      _notify();
    }
  }

  /// 降参待ちを `false` で完了させ、反転待ち・タイマー・購読を解除します。
  ///
  /// ロビーに引き渡していない接続には終了を要求します。非同期の切断完了は待ちません。
  @override
  void dispose() {
    _disposed = true;

    
    _forfeitAckTimeout?.cancel();
    _forfeitAckTimeout = null;
    final c = _forfeitAckCompleter;
    _forfeitAckCompleter = null;
    if (c != null && !c.isCompleted) {
      c.complete(false);
    }

    
    _cancelFlipWait();
    _cancelFlipWait();

    _sub?.cancel();
    _sub = null;

    _uiFinishedFallbackTimer?.cancel();
    _uiFinishedFallbackTimer = null;

    _turnCountdown?.dispose();

    if (_closeSocketOnDispose) {
      unawaited(_ws.close());
    }

    _uiEvents.close();
    super.dispose();
  }
}
