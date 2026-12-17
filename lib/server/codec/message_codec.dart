// ホストの受信境界で JSON テキストを読み、セッション管理が要求の種類と引数を参照する形にします。


import 'dart:convert';


/// 文字列の種別と、受信した JSON オブジェクト全体を保持する要求です。
class IncomingMessage {
  
  /// セッション管理が分岐に使う要求種別です。
  final String type;

  
  /// `type` を含むトップレベルの値です。
  ///
  /// 要求の引数はここから読みます。
  final Map<String, dynamic> data;

  
  /// [type] と元の [data] を関連付けます。
  const IncomingMessage({required this.type, required this.data});

  
  /// [key] の値が [T] に適合するときだけ返し、欠落や型の不一致では `null` を返します。
  T? read<T>(String key) {
    
    final v = data[key];

    
    if (v is T) return v;

    
    return null;
  }

  
  /// 値が `null` の場合も含め、[data] に [key] が含まれるかどうか。
  bool containsKey(String key) => data.containsKey(key);
}


/// サーバーが受け付ける JSON 要求の外形を検査するデコーダーです。
class MessageCodec {
  
  /// [raw] を JSON オブジェクトとして読み、空でない文字列の種別を取り出します。
  ///
  /// 入力が文字列でない、オブジェクトでない、または種別が不正なら `null` を返します。
  /// 文字列自体が不正な JSON なら [FormatException] が呼び出し元に伝わります。
  IncomingMessage? decode(Object? raw) {
    
    if (raw is! String) return null;

    
    final dynamic decoded = jsonDecode(raw);

    
    if (decoded is! Map<String, dynamic>) return null;

    
    final type = decoded['type'];

    
    if (type is! String || type.isEmpty) return null;

    return IncomingMessage(type: type, data: decoded);
  }
}
