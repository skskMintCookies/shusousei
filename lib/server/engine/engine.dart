// ホストで山札と手札を管理し、両席の配置から属性相性・中央効果・試合の勝敗を決定します。


import 'dart:math';
import '../models/card_data.dart';
import '../models/move.dart';
import 'matchup.dart';
import 'state.dart';
import 'types.dart';


/// セッションから渡された [GameState] にカードゲームの規則を適用するエンジンです。
///
/// 通信、提出期限、演出完了の待機、切断時の裁定はセッション側が担当します。
class ShusouseiEngine {

  
  /// 山札を混ぜるときと未選択の枠を自動補完するときに使う乱数源です。
  final Random _rng;

  
  /// [rng] を両席のシャッフルと自動補完で共有し、省略時には新しい乱数源を作ります。
  ShusouseiEngine({Random? rng}) : _rng = rng ?? Random();

  
  
  /// 左から 0 始まりの位置 [slotIndex] が、効果を判定する中央枠かどうか。
  bool _isCenterSlot(int slotIndex) => slotIndex == 1;

  
  /// [allCards] の全 ID を各席の山札に入れ、ライフ 5・ターン 1 の状態を返します。
  ///
  /// 両席の山札は別々に混ぜ、山札が尽きない範囲で 5 枚まで配ります。
  /// カード ID による照合を前提とし、カタログの重複や枚数の検査は行いません。
  GameState newGame(List<CardData> allCards) {

    
    final cardsById = {for (final c in allCards) c.id: c};

    
    final allIds = allCards.map((c) => c.id).toList();

    
    allIds.shuffle(_rng);

    
    final deckA = List<String>.from(allIds)..shuffle(_rng);

    
    final deckB = List<String>.from(allIds)..shuffle(_rng);

    
    final a = PlayerState(
        life: 5, deck: deckA, hand: [], discard: [], consecutiveTimeouts: 0);

    
    final b = PlayerState(
        life: 5, deck: deckB, hand: [], discard: [], consecutiveTimeouts: 0);

    
    final s = GameState(
        turn: 1,
        cardsById: cardsById,
        a: a,
        b: b,
        finished: false,
        winner: null);
    _refillHand(s.a);
    _refillHand(s.b);
    return s;
  }

  
  
  /// [p] の山札の末尾から引き、手札が 5 枚になるか山札が尽きたところで止めます。
  void _refillHand(PlayerState p) {
    while (p.hand.length < 5 && p.deck.isNotEmpty) {
      p.hand.add(p.deck.removeLast());
    }
  }

  
  
  
  /// 指定済みの [left]・[mid]・[right] を残し、空き枠だけを [p] の手札から無作為に埋めます。
  ///
  /// 指定 ID と同じ ID は抽選対象から除きます。指定済み ID 自体の妥当性は検査せず、
  /// 未選択の枠より候補が少なければ、空のリストから引こうとして失敗します。手札の内容は変更しません。
  Move autoCompleteMove(PlayerState p,
      {String? left, String? mid, String? right}) {

    
    final chosen = <String>[];
    if (left != null) chosen.add(left);
    if (mid != null) chosen.add(mid);
    if (right != null) chosen.add(right);

    
    final remainingHand =
        List<String>.from(p.hand.where((id) => !chosen.contains(id)));
    remainingHand.shuffle(_rng);

    
    String pickOr(String? v) => v ?? remainingHand.removeLast();

    return Move(
      left: pickOr(left),
      mid: pickOr(mid),
      right: pickOr(right),
    );
  }

  
  /// [moveA] と [moveB] を解決し、[state] を更新して解決前のターン番号とダメージ内訳を返します。
  ///
  /// 終了済みなら [StateError]、配置に重複または手札にない ID があれば [ArgumentError] を送出します。
  /// 両席の配置を検査してから手札を消費します。手札の ID はすべてカード定義に存在することが前提です。
  TurnResolution resolveTurn(GameState state, Move moveA, Move moveB) {

    
    if (state.finished) {
      throw StateError('Game already finished');
    }

    
    final turn = state.turn;

    
    _validateMove(state.a, moveA);
    _validateMove(state.b, moveB);

    
    final lifeAtStartA = state.a.life;
    final lifeAtStartB = state.b.life;

    
    _applyMoveRemoveFromHand(state.a, moveA);
    _applyMoveRemoveFromHand(state.b, moveB);

    
    
    final aCards = moveA.ids.map((id) => state.cardsById[id]!).toList();
    final bCards = moveB.ids.map((id) => state.cardsById[id]!).toList();

    
    // 同じ位置同士を A 席の視点で照合し、B 席には勝敗を反転した結果を渡します。
    final aRes = <SlotResult>[
      matchup(aCards[0].attrId, bCards[0].attrId),
      matchup(aCards[1].attrId, bCards[1].attrId),
      matchup(aCards[2].attrId, bCards[2].attrId),
    ];

    
    final bRes = aRes.map((r) {
      switch (r) {
        case SlotResult.win:
          return SlotResult.lose;
        case SlotResult.lose:
          return SlotResult.win;
        case SlotResult.draw:
          return SlotResult.draw;
      }
    }).toList();

    
    final baseDamageA = aRes.where((r) => r == SlotResult.win).length;
    final baseDamageB = bRes.where((r) => r == SlotResult.win).length;

    
    int bonusA = 0;
    int bonusB = 0;

    
    int reductionA = 0;
    int reductionB = 0;

    
    const midIndex = 1;

    
    final aMid = aCards[midIndex];
    final bMid = bCards[midIndex];

    
    final aEffectAllowed = _isCenterSlot(midIndex) && moveA.mid == aMid.id;
    final bEffectAllowed = _isCenterSlot(midIndex) && moveB.mid == bMid.id;

    
    // 中央で勝った席は SPARK_CHAIN で 1 点、LAST_ORDER では開始時のライフが 3 以下なら 2 点を加算します。
    if (aEffectAllowed &&
        aMid.effectId == 'LAST_ORDER' &&
        aRes[midIndex] == SlotResult.win &&
        lifeAtStartA <= 3) {
      bonusA += 2;
    } else if (aEffectAllowed &&
        aMid.effectId == 'SPARK_CHAIN' &&
        aRes[midIndex] == SlotResult.win) {
      bonusA += 1;
    }

    if (bEffectAllowed &&
        bMid.effectId == 'LAST_ORDER' &&
        bRes[midIndex] == SlotResult.win &&
        lifeAtStartB <= 3) {
      bonusB += 2;
    } else if (bEffectAllowed &&
        bMid.effectId == 'SPARK_CHAIN' &&
        bRes[midIndex] == SlotResult.win) {
      bonusB += 1;
    }

    
    if (aEffectAllowed &&
        aMid.effectId == 'DRY_SHIELD' &&
        aRes[midIndex] == SlotResult.lose) {
      reductionA = 1;
    }
    if (bEffectAllowed &&
        bMid.effectId == 'DRY_SHIELD' &&
        bRes[midIndex] == SlotResult.lose) {
      reductionB = 1;
    }

    
    int finalDamageA = baseDamageA + bonusA;
    int finalDamageB = baseDamageB + bonusB;

    
    
    // 中央で負けた席の DRY_SHIELD は、相手の合計ダメージから 1 点を引きます。両席の値が揃ってからライフに反映します。
    finalDamageA = max(0, finalDamageA - reductionB);
    finalDamageB = max(0, finalDamageB - reductionA);

    
    state.b.life = max(0, state.b.life - finalDamageA);
    state.a.life = max(0, state.a.life - finalDamageB);

    
    final aBlind = aEffectAllowed && aMid.effectId == 'BLIND_AROMA';
    final bBlind = bEffectAllowed && bMid.effectId == 'BLIND_AROMA';

    
    final unusedA = List<String>.from(state.a.hand);
    final unusedB = List<String>.from(state.b.hand);

    
    // BLIND_AROMA が隠すのは配置した 3 枚の捨て札だけで、使わずに捨てる手札には適用しません。
    for (final id in moveA.ids) {
      state.a.discard.add(DiscardEntry(
          cardId: id, isBlindForOpponent: aBlind, turnIndex: turn));
    }
    
    for (final id in moveB.ids) {
      state.b.discard.add(DiscardEntry(
          cardId: id, isBlindForOpponent: bBlind, turnIndex: turn));
    }

    
    for (final id in unusedA) {
      state.a.discard.add(
          DiscardEntry(cardId: id, isBlindForOpponent: false, turnIndex: turn));
    }
    
    for (final id in unusedB) {
      state.b.discard.add(
          DiscardEntry(cardId: id, isBlindForOpponent: false, turnIndex: turn));
    }

    
    state.a.hand.clear();
    state.b.hand.clear();

    _checkFinish(state);

    
    
    
    // ライフによる決着を優先し、双方が生存して第 3 ターンを終えた場合は残りライフを比べます。
    if (!state.finished && turn >= 3) {
      state.finished = true;
      if (state.a.life == state.b.life) {
        state.winner = null;
      } else {
        state.winner = (state.a.life > state.b.life) ? 'A' : 'B';
      }
    }

    
    if (!state.finished) {
      state.turn = turn + 1;
      _refillHand(state.a);
      _refillHand(state.b);
    }

    
    return TurnResolution(
      turnNumber: turn,
      aSlotResults: aRes,
      bSlotResults: bRes,
      baseDamageA: baseDamageA,
      baseDamageB: baseDamageB,
      bonusDamageA: bonusA,
      bonusDamageB: bonusB,
      reductionA: reductionA,
      reductionB: reductionB,
      finalDamageA: finalDamageA,
      finalDamageB: finalDamageB,
    );
  }

  
  /// [m] の 3 枚が互いに異なり、すべて [p] の手札にあることを検査します。
  ///
  /// 違反があれば手札を変更せず [ArgumentError] を送出します。
  void _validateMove(PlayerState p, Move m) {
    
    final ids = m.ids.toList();

    
    final unique = ids.toSet();
    if (unique.length != ids.length) {
      throw ArgumentError('Duplicate card in move');
    }

    
    for (final id in ids) {
      if (!p.hand.contains(id)) throw ArgumentError('Card not in hand: $id');
    }
  }

  
  /// 検査済みの [m] に含まれる 3 枚を [p] の手札から取り除きます。
  void _applyMoveRemoveFromHand(PlayerState p, Move m) {
    p.hand.remove(m.left);
    p.hand.remove(m.mid);
    p.hand.remove(m.right);
  }

  
  
  
  /// ダメージ適用後の [s] でライフが尽きた席があれば決着とし、双方が尽きた場合は引き分けにします。
  void _checkFinish(GameState s) {
    if (s.a.life <= 0 && s.b.life <= 0) {
      s.finished = true;

      s.winner = null;
      return;
    }
    if (s.a.life <= 0) {
      s.finished = true;
      s.winner = 'B';
      return;
    }
    if (s.b.life <= 0) {
      s.finished = true;
      s.winner = 'A';
      return;
    }
  }
}
