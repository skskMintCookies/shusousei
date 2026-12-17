// セッションの応答を JSON 化する直前のマップに組み立てます。宛先選択と実際の送信は配信側が行います。


import '../models/move.dart';
import 'room.dart';
import 'room_view.dart';
import 'seat.dart';


/// クライアントに渡すセッションイベントの種別とデータ構造を定める生成処理です。
class SessionEvents {
  
  /// [message] をトップレベルとペイロードに置き、[extra] をペイロードに重ねます。
  static Map<String, dynamic> error(String message,
      {Map<String, dynamic>? extra}) {
    return {
      'type': 'error',
      'message': message,
      'payload': {'message': message, if (extra != null) ...extra},
    };
  }

  
  /// 受信者の [player] と [sessionId] を、トップレベルとペイロードの双方に含めます。
  static Map<String, dynamic> sessionJoined({
    required String sessionId,
    required Seat player,
  }) {
    return {
      'type': 'session_joined',
      'sessionId': sessionId,
      'player': player.wire,
      'payload': {
        'sessionId': sessionId,
        'player': player.wire,
      },
    };
  }

  
  /// [viewer] から見た [room] の公開状態をペイロードにした状態通知です。
  static Map<String, dynamic> state(MatchSession room, Seat viewer) {
    return {
      'type': 'state',
      'payload': RoomView.build(room, viewer),
    };
  }

  
  /// 準備待ちが期限切れになった [seat] をトップレベルとペイロードに載せます。
  static Map<String, dynamic> readyWaitExpired({required Seat seat}) {
    return {
      'type': 'ready_wait_expired',
      'seat': seat.wire,
      'payload': {'seat': seat.wire},
    };
  }

  
  /// 解決した [turnNumber] の配置・枠ごとの勝敗・ダメージ内訳を両席共通のペイロードにします。
  ///
  /// [aMove] と [bMove] は左・中央・右の ID、[aSlotResults] と [bSlotResults] は
  /// 同じ順の席別の勝敗番号です。基本・追加・最終ダメージは与える側、軽減量は受ける側を示します。
  static Map<String, dynamic> turnResult({
    required int turnNumber,
    required Move aMove,
    required Move bMove,
    required List<int> aSlotResults,
    required List<int> bSlotResults,
    required int baseDamageA,
    required int baseDamageB,
    required int bonusDamageA,
    required int bonusDamageB,
    required int reductionA,
    required int reductionB,
    required int finalDamageA,
    required int finalDamageB,
  }) {
    final payload = {
      'turnNumber': turnNumber,
      'aMove': {'left': aMove.left, 'mid': aMove.mid, 'right': aMove.right},
      'bMove': {'left': bMove.left, 'mid': bMove.mid, 'right': bMove.right},
      'aSlotResults': aSlotResults,
      'bSlotResults': bSlotResults,
      'baseDamageA': baseDamageA,
      'baseDamageB': baseDamageB,
      'bonusDamageA': bonusDamageA,
      'bonusDamageB': bonusDamageB,
      'reductionA': reductionA,
      'reductionB': reductionB,
      'finalDamageA': finalDamageA,
      'finalDamageB': finalDamageB,
    };
    return {
      'type': 'turn_result',
      'payload': payload,
    };
  }

  
  /// 勝者の席 [winnerWire]、[reason]、閲覧席向けの [finalState] を含む終了通知です。
  ///
  /// 各値はトップレベルとペイロードの両方に置きます。引き分けでは勝者が、通常決着では理由が `null` となります。
  static Map<String, dynamic> gameOver({
    required String? winnerWire,
    required Map<String, dynamic> finalState,
    String? reason,
  }) {
    return {
      'type': 'game_over',
      'winner': winnerWire,
      'reason': reason,
      'finalState': finalState,
      'payload': {
        'winner': winnerWire,
        'reason': reason,
        'finalState': finalState,
      },
    };
  }

  
  /// [reason] をトップレベルに、リセット後の [state] をペイロードに置く無効試合通知です。
  static Map<String, dynamic> noContest({
    required String reason,
    required Map<String, dynamic> state,
  }) {
    return {
      'type': 'no_contest',
      'reason': reason,
      'payload': state,
    };
  }
}
