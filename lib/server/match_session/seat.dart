// サーバー内部の着席順と、JSON 上の席識別子の対応を定義します。



/// 対戦セッションでプレイヤーを区別する 2 席です。
enum Seat {
  
  /// 同じ条件の待機列で先に待っていた参加者の席です。
  a('A'),

  
  /// 相手が待っている待機列に到着し、マッチングを成立させた参加者の席です。
  b('B');

  
  /// 通信メッセージのプレイヤー識別子や勝者として使う大文字 1 文字です。
  final String wire;

  
  /// サーバー内の値に対応する通信上の文字列を保持します。
  const Seat(this.wire);

  
  /// [wire] が `A` または `B` なら対応する席を返し、それ以外なら [ArgumentError] を送出します。
  static Seat fromWire(String wire) {
    switch (wire) {
      case 'A':
        return Seat.a;
      case 'B':
        return Seat.b;
      default:
        throw ArgumentError.value(wire, 'wire', 'Unknown seat');
    }
  }

  
  /// この席の対戦相手にあたる席です。
  Seat get opponent => this == Seat.a ? Seat.b : Seat.a;
}
