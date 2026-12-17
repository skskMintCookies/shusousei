// 通信メッセージから画面表示に使う値を取り出す拡張です。スカラー値とコレクションで型不一致時の扱いが異なります。



/// 文字列キーの受信マップから、必要な型の値、既定値、または `null` を読み取る拡張です。
extension MapRead on Map<String, dynamic> {
  
  
  /// [k] が真偽値ならその値を、欠落または異なる型なら [d] を返します。
  bool b(String k, [bool d = false]) => this[k] is bool ? this[k] as bool : d;

  
  
  /// [k] が整数ならその値を、それ以外なら [d] を返します。小数は整数に変換しません。
  int i(String k, [int d = 0]) => this[k] is int ? this[k] as int : d;

  
  
  
  
  /// [k] が数値なら整数として返し、欠落または数値以外では `null` を返します。
  int? iOrNull(String k) {
    final v = this[k];
    if (v is int) return v;
    if (v is num) return v.toInt();
    return null;
  }

  
  
  /// [k] が文字列なら空文字列もそのまま返し、欠落または異なる型なら [d] を返します。
  String s(String k, [String d = ""]) =>
      this[k] is String ? this[k] as String : d;

  
  
  /// [k] の文字列を返します。欠落または型不一致の `null` と、実際の空文字列を区別します。
  String? sOrNull(String k) => this[k] is String ? this[k] as String : null;

  
  
  
  /// [k] のマップを文字列キーのビューとして返します。欠落または `null` は空、マップ以外は型エラーです。
  Map<String, dynamic> m(String k) =>
      (this[k] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};

  
  
  /// [k] のリストを返します。欠落または `null` は空リスト、リスト以外は型エラーです。
  List<dynamic> l(String k) => (this[k] as List?) ?? const <dynamic>[];

  
  
  
  /// [k] のリストを文字列要素のビューとして返します。欠落または `null` なら空、異なる型の要素は読み出し時に型エラーになります。
  List<String> ls(String k) =>
      (this[k] as List?)?.cast<String>() ?? const <String>[];
}
