// Nearby のマップ形式の送受信を、ロビーと対戦画面の通信契約に接続します。カードカタログ用の購読もここで管理します。


import '../../application/ports/game_server_port.dart';
import '../card_catalog/card_catalog_repository.dart';
import 'nearby_client.dart';
import 'protocol_messages.dart';
import '../../protocol/protocol_types.dart';

import 'dart:async';


/// [NearbyClient] を型付きの要求・通知に変換し、カード一覧の共有リポジトリにも通知を渡すアダプターです。
class GameServerTransport implements GameServerPort {
  
  /// 接続確立画面から引き継ぎ、送受信と終了を委ねる通信クライアントです。
  final NearbyClient _client;

  
  /// 画面による通知の購読とは独立した、カードカタログ受信用の購読です。
  StreamSubscription? _cardCatalogSub;

  
  /// 既存のキャッシュに応じてカタログを要求し、応答・ストリームエラー・終了をリポジトリへ渡します。
  GameServerTransport._(this._client) {
    final repo = CardCatalogRepository.instance;
    
    if (repo.isLoaded) {
      _client.send({
        'type': IncomingTypes.requestCardCatalog,
        'knownVersion': repo.version,
      });
    } else {
      
      // 未取得の場合は 500 ミリ秒後にも未取得であれば版を付けずに要求します。
      Timer(const Duration(milliseconds: 500), () {
        if (repo.isLoaded) return;
        _client.send({'type': IncomingTypes.requestCardCatalog});
      });
    }

    
    _cardCatalogSub = _client.messages.listen(
      (m) {
        if (m['type'] != OutgoingTypes.cardCatalog) return;
        try {
          CardCatalogRepository.instance.acceptFromServerPayload(
            m['payload'] ?? m,
          );
        } catch (e, st) {
          CardCatalogRepository.instance.completeError(e, st);
        }
      },
      onDone: () {
        
        CardCatalogRepository.instance.completeError(
          StateError(
            'Connection closed before ${OutgoingTypes.cardCatalog} was received',
          ),
        );
      },
      onError: (Object e, StackTrace st) {
        CardCatalogRepository.instance.completeError(e, st);
      },
    );
  }
  
  /// 既存の [client] を引き継ぎ、カードカタログの要求と購読を開始します。
  factory GameServerTransport.fromClient(NearbyClient client) {
    return GameServerTransport._(client);
  }

  
  /// 各受信マップを [ServerMessage] に変換するブロードキャストストリームです。
  @override
  Stream<ServerMessage> get messages =>
      _client.messages.map((m) => ServerMessage.fromJson(m));

  
  /// [msg] をマップにしてクライアントに渡します。返る Future は相手の受信や応答を保証しません。
  @override
  Future<void> send(ClientMessage msg) async {
    _client.send(msg.toJson());
  }

  
  /// カタログ購読の解除を待ち、未完了の取得をエラーで終了させてからクライアントを閉じます。
  @override
  Future<void> close() async {
    await _cardCatalogSub?.cancel();
    _cardCatalogSub = null;

    
    CardCatalogRepository.instance.completeError(
      StateError(
        'Connection closed before ${OutgoingTypes.cardCatalog} was received',
      ),
    );

    _client.close();
  }
}
