// 盤面の捨て札枚数から開く一覧。サーバーが閲覧者向けに返したカード情報を、画像と長押しプレビューに反映します。


import 'package:flutter/material.dart';
import '../online_match_animation_constants.dart';

import '../../../../shared/map_read.dart';

import '../../../widgets/card_image.dart';
import '../../../widgets/hold_to_preview_card.dart';

import '../../../../domain/entities/card.dart';
import '../../online_match_controller.dart';



/// [controller] が保持する対戦状態から [seat] の捨て札を取り出し、[context] に一覧を開きます。
///
/// 対戦状態が未受信なら何も開きません。一覧は呼び出し時に取り出した内容で、
/// ダイアログが閉じるまで待機しません。
void showDiscardDialog(
  BuildContext context, {
  required OnlineMatchController controller,
  required String seat,
}) {
  final st = controller.state;
  if (st == null) return;

  final players = st.m('players');
  final p = players.m(seat);

  // 捨て札の順序を保ち、カード情報を表すマップだけを取り出します。
  List<Map<String, dynamic>> discardOf(Map<String, dynamic> p) {
    final raw = p.l('discard');
    return raw.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
  }

  final discard = discardOf(p);
  final title = (seat == controller.seat) ? '自分 捨て札' : '相手 捨て札';

  Widget cardBackThumb() {
    return Stack(
      fit: StackFit.expand,
      children: [
        
        const CardImage(cardId: null, faceDown: true, borderRadius: 0),
      ],
    );
  }

  Widget faceUpThumb(CardEntity c) {
    return Stack(
      fit: StackFit.expand,
      children: [CardImage(cardId: c.id, faceDown: false, borderRadius: 0)],
    );
  }

  Widget unknownThumb() {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.black12),
        color: Colors.white,
      ),
      child: const Center(child: Icon(Icons.warning_amber_outlined)),
    );
  }

  // 裏向き指定は閲覧者によらず優先し、相手への非公開指定は相手の捨て札を見ている場合だけ適用します。
  // この条件は試合終了後も変わりません。ターン結果として両席に配信した配置とは別の表示です。
  bool isFaceDownForViewer(Map<String, dynamic> e) {
    if (e.b('faceDown')) return true;
    final blindRule = e.b('isBlindForOpponent');
    final viewingOpponent = seat != controller.seat;
    return blindRule && viewingOpponent;
  }

  Widget grid(List<Map<String, dynamic>> discard) {
    if (discard.isEmpty) {
      return const Center(child: Text('捨て札はありません。'));
    }

    return GridView.count(
      crossAxisCount: 5,
      childAspectRatio: 2 / 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 5, 
      crossAxisSpacing: 5, 
      children: [
        for (final e in discard)
          Builder(
            builder: (context) {
              final faceDown = isFaceDownForViewer(e);
              final cardId = faceDown ? null : e.sOrNull('cardId');

              Widget thumb;

              // 裏向きまたはID未取得なら裏面、既知のIDなら表面、カタログにないIDなら警告アイコンを表示します。
              if (faceDown || cardId == null) {
                thumb = cardBackThumb();
              } else {
                final c = controller.cards[cardId];
                if (c == null) {
                  thumb = unknownThumb();
                } else {
                  thumb = faceUpThumb(c);
                }
              }

              return HoldToPreviewCard(
                cardId: cardId,
                faceDown: faceDown,
                
                longPressDelay: kOnlineMatchLongPressPreviewDelay,
                child: thumb,
              );
            },
          ),
      ],
    );
  }

  showDialog(
    context: context,
    builder: (context) {
      final size = MediaQuery.of(context).size;

      
      final dialogW = size.width * 0.96;
      final dialogH = size.height * 0.66;

      return Dialog(
        
        insetPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: SizedBox(
          width: dialogW,
          height: dialogH,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const Text(
                  '※ 一部のカードは効果により相手には裏向きのまま表示され、試合終了まで非公開です。',
                  style: TextStyle(fontSize: 12),
                ),
                Text(
                  '枚数: ${discard.length}',
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 8),

                
                Expanded(child: grid(discard)),

                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('閉じる'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
