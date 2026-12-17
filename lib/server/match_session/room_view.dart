// ホスト内の全情報から、状態・終了・無効試合の通知で 1 席に見せる JSON データを組み立てます。


import '../engine/state.dart';
import 'room.dart';
import 'room_config.dart';
import 'seat.dart';


/// ロビーと試合の状態を閲覧席の視点に変換する公開データの構築処理です。
class RoomView {
  
  /// [room] の状態を [viewer] 向けのマップにします。
  ///
  /// ロビーではターンを 0 とし、準備状況と待機期限を返します。試合中と終了後は
  /// 自席の手札だけを含めます。期限とホストの現在時刻はエポックミリ秒で表します。
  static Map<String, dynamic> build(MatchSession room, Seat viewer) {
    final s = room.state;

    if (s == null) {
      return {
        'turn': 0,
        'finished': false,
        'winner': null,
        'matchNumber': room.matchNumber,
        'maxMatches': RoomConfig.maxMatches,
        'readyWaitExpiresAt': room.readyWaitDeadline?.millisecondsSinceEpoch,
        'readyWaitSeat': room.readyWaitSeat,
        'players': {
          'A': {
            'name': room.a?.name,
            'ready': room.a?.ready ?? false,
          },
          'B': {
            'name': room.b?.name,
            'ready': room.b?.ready ?? false,
          },
        },
      };
    }

    // 手札は相手には枚数のみです。捨て札は各項目の公開条件に従い、伏せる場合は ID を null にします。
    Map<String, dynamic> playerView(PlayerState p, {required bool isSelf}) {
      final discard = p.discard.map((e) {
        final faceDown = (!isSelf) && e.isBlindForOpponent;
        return {
          'faceDown': faceDown,
          'isBlindForOpponent': e.isBlindForOpponent,
          'turnIndex': e.turnIndex,
          'cardId': faceDown ? null : e.cardId,
        };
      }).toList();

      return {
        'life': p.life,
        'hand': isSelf ? List.of(p.hand) : null,
        'handSize': p.hand.length,
        'deckSize': p.deck.length,
        'discard': discard,
        'consecutiveTimeouts': p.consecutiveTimeouts,
      };
    }

    final isViewerA = viewer == Seat.a;
    return {
      'turn': s.turn,
      'finished': s.finished,
      'winner': s.winner,
      // 終了が最優先です。両者の提出直後と演出完了待ちはともに revealing、一方だけの提出は waiting_reveal です。
      'phase': s.finished
          ? 'resolved'
          : room.awaitingRevealDone
              ? 'revealing'
              : (room.pendingA != null && room.pendingB != null)
                  ? 'revealing'
                  : (room.pendingA != null || room.pendingB != null)
                      ? 'waiting_reveal'
                      : 'selecting',
      // 選択途中の ID は送らず、各枠が埋まったかだけを示します。提出済みなら全枠を選択済みとして見せます。
      'selections': {
        'A': {
          'draft': {
            'L': (room.pendingA != null) || (room.draftA['left'] != null),
            'M': (room.pendingA != null) || (room.draftA['mid'] != null),
            'R': (room.pendingA != null) || (room.draftA['right'] != null),
          },
          'submitted': room.pendingA != null,
        },
        'B': {
          'draft': {
            'L': (room.pendingB != null) || (room.draftB['left'] != null),
            'M': (room.pendingB != null) || (room.draftB['mid'] != null),
            'R': (room.pendingB != null) || (room.draftB['right'] != null),
          },
          'submitted': room.pendingB != null,
        },
      },
      'turnExpiresAt': room.turnDeadline?.millisecondsSinceEpoch,
      'serverNow': DateTime.now().millisecondsSinceEpoch,
      'matchNumber': room.matchNumber,
      'maxMatches': RoomConfig.maxMatches,
      'players': {
        'A': {
          'name': room.a?.name,
          'ready': room.a?.ready ?? false,
          ...playerView(s.a, isSelf: isViewerA),
        },
        'B': {
          'name': room.b?.name,
          'ready': room.b?.ready ?? false,
          ...playerView(s.b, isSelf: !isViewerA),
        },
      },
    };
  }
}
