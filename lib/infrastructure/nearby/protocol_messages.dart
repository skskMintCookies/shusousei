// 対戦画面・ロビーから送る要求をマップに変換し、受信通知を種別、ペイロード、元のマップに分けます。


import '../../protocol/protocol_types.dart';


/// クライアントからホストへ送る要求の共通表現です。
abstract class ClientMessage {
  /// 種別を `type`、引数を同じ階層のキーに置いた、送信用のマップを返します。
  Map<String, dynamic> toJson();
}



/// 合言葉とプロトコル版を指定し、ホストの対戦待ち行列への参加を要求します。
class MatchRequest implements ClientMessage {
  
  /// 同じプロトコル版の待機者を合言葉別に組み合わせるための値です。
  final String passphrase;

  
  /// 参加する座席に対応付ける表示名です。
  final String name;

  
  /// ホストが受理可否を判定する対戦プロトコルの版です。
  final String clientVersion;

  /// ロビーが接続に結び付ける合言葉、名前、通信版を指定します。
  const MatchRequest({
    required this.passphrase,
    required this.name,
    required this.clientVersion,
  });

  @override
  Map<String, dynamic> toJson() => {
        'type': IncomingTypes.match,
        'passphrase': passphrase,
        'name': name,
        'clientVersion': clientVersion,
      };
}


/// 参加済みの座席が試合開始の準備を終えたことを伝える要求です。
class ReadyRequest implements ClientMessage {
  
  const ReadyRequest();

  
  @override
  Map<String, dynamic> toJson() => {'type': IncomingTypes.ready};
}


/// 現在のターンの左・中央・右の配置をホストに提出する要求です。
class SubmitMoveRequest implements ClientMessage {
  
  /// 提出の対象となる、1 から始まるターン番号です。
  final int turn;

  
  
  /// 左の位置に提出する手札のカード ID です。
  final String left;

  
  
  /// 中央の位置に提出する手札のカード ID です。
  final String mid;

  
  
  /// 右の位置に提出する手札のカード ID です。
  final String right;

  
  /// [turn] と三つの配置をひとまとめにします。手札との照合はここでは行いません。
  const SubmitMoveRequest({
    required this.turn,
    required this.left,
    required this.mid,
    required this.right,
  });

  
  @override
  Map<String, dynamic> toJson() => {
    'type': IncomingTypes.submitMove,
    'turn': turn,
    'left': left,
    'mid': mid,
    'right': right,
  };
}


/// 確定前の配置をホストに送り、期限切れ時の自動補完に使う下書きを更新する要求です。
class DraftMoveRequest implements ClientMessage {
  
  /// 下書きが対応するターン番号です。別ターンの更新は採用されません。
  final int turn;

  
  
  /// 左位置のカード ID です。`null` は未配置を表します。
  final String? left;

  
  
  /// 中央位置のカード ID です。`null` は未配置を表します。
  final String? mid;

  
  
  /// 右位置のカード ID です。`null` は未配置を表します。
  final String? right;

  
  /// [turn] の三つの位置をまとめて伝えます。省略した位置も `null` として送ります。
  const DraftMoveRequest({required this.turn, this.left, this.mid, this.right});

  
  @override
  Map<String, dynamic> toJson() => {
    'type': IncomingTypes.draftMove,
    'turn': turn,
    'left': left,
    'mid': mid,
    'right': right,
  };
}



/// 待機の取り消しまたは退室を伝え、ホスト側で接続の終了処理を行うための要求です。
class LeaveRequest implements ClientMessage {
  const LeaveRequest();

  @override
  Map<String, dynamic> toJson() => {'type': IncomingTypes.leave};
}



/// 結果の公開演出を終えた座席から、ホストへ進行再開の準備を伝える要求です。
class RevealDoneRequest implements ClientMessage {
  /// ホストが公開完了を待っているターン番号です。解決済みの結果番号ではなく、進行後の状態の番号を送ります。
  final int turn;

  /// [turn] を明示して、別ターンの完了通知が現在の待機を解除しないようにします。
  const RevealDoneRequest({required this.turn});

  @override
  Map<String, dynamic> toJson() => {
    'type': IncomingTypes.revealDone,
    'turn': turn,
  };
}





/// 進行中の試合の降参をホストに求める要求です。要求の送信自体は試合終了の確認ではありません。
class ForfeitRequest implements ClientMessage {
  const ForfeitRequest();

  @override
  Map<String, dynamic> toJson() => {'type': IncomingTypes.forfeit};
}


/// 受信通知の共通部分を読み取り、イベント固有の最上位フィールドも保持する表現です。
class ServerMessage {

  
  /// 通知の種別です。キーがない場合または値が `null` の場合は空文字列です。
  final String type;

  
  /// `payload` がマップである場合の内容です。それ以外の場合は空のマップです。
  final Map<String, dynamic> payload;

  
  /// 変換前のマップです。座席情報や最終状態など、ペイロードの外にある値も含みます。
  final Map<String, dynamic> raw;

  
  /// 判別用の種別と二つのデータ参照を組み合わせます。元のマップの複製は行いません。
  const ServerMessage({
    required this.type,
    required this.payload,
    required this.raw,
  });

  
  /// [json] から種別とペイロードを読み取り、元のマップも参照できる形で返します。
  ///
  /// `type` が文字列でも `null` でもない場合は型変換に失敗します。未知の文字列はこの段階では拒否しません。
  factory ServerMessage.fromJson(Map<String, dynamic> json) {

    
    final t = (json['type'] as String?) ?? '';

    
    final p = (json['payload'] is Map)
        ? (json['payload'] as Map).cast<String, dynamic>()
        : <String, dynamic>{};

    return ServerMessage(type: t, payload: p, raw: json);
  }
}
