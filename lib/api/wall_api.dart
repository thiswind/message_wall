import 'dart:convert';

import 'package:http/http.dart' as http;

/// 接口出错时抛出，[message] 是给用户看的一句话。
class WallException implements Exception {
  WallException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 一条留言。
class Note {
  const Note({
    required this.id,
    required this.uid,
    required this.nick,
    required this.text,
    required this.color,
    required this.likes,
    required this.at,
  });

  factory Note.fromJson(Map<dynamic, dynamic> json) {
    final rawColor = json['color'];
    var color = 0xFFE8853D;
    if (rawColor is String && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(rawColor)) {
      color = int.parse(rawColor.substring(1), radix: 16) | 0xFF000000;
    }
    return Note(
      id: json['id'] as String? ?? '',
      uid: json['uid'] as String? ?? '',
      nick: json['nick'] as String? ?? '同学',
      text: json['text'] as String? ?? '',
      color: color,
      likes: (json['likes'] as num?)?.toInt() ?? 0,
      at: (json['at'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;

  /// 发布者的匿名身份（8 位随机串）。用于"屏蔽此人"，不含个人信息。
  final String uid;
  final String nick;
  final String text;
  final int color;
  final int likes;
  final int at;
}

/// 一面留言墙。
class Wall {
  const Wall({required this.pin, required this.notes});

  factory Wall.fromJson(Map<dynamic, dynamic> json) {
    final raw = json['notes'];
    return Wall(
      pin: json['pin'] as String? ?? '',
      notes: raw is List
          ? raw.whereType<Map>().map(Note.fromJson).toList()
          : const [],
    );
  }

  final String pin;
  final List<Note> notes;

  /// 最新的排在前面。
  List<Note> get newestFirst => notes.reversed.toList();
}

/// 建墙的结果：墙号 + 管理口令（口令只在这里出现一次，建墙的人要自己收好）。
class CreatedWall {
  const CreatedWall({required this.pin, required this.adminKey});
  final String pin;
  final String adminKey;
}

/// 留言墙的接口客户端。服务端是普通的 HTTP 接口，这里只有几个动作。
class WallApi {
  WallApi({required this.serverUrl, http.Client? client})
      : _client = client ?? http.Client();

  /// 服务端地址，比如 https://message-wall.example.com
  final String serverUrl;
  final http.Client _client;

  String get _base => serverUrl.trim().replaceFirst(RegExp(r'/+$'), '');

  /// 新建一面墙，返回墙号和管理口令。
  Future<CreatedWall> createWall() async {
    final data = await _get('$_base/api/wall');
    final pin = data['pin'];
    if (pin is! String || pin.isEmpty) {
      throw WallException('服务端没有返回墙号');
    }
    return CreatedWall(
      pin: pin,
      adminKey: data['adminKey'] as String? ?? '',
    );
  }

  /// 读一面墙。
  Future<Wall> fetchWall(String pin) async {
    final data = await _get('$_base/api/wall?pin=$pin');
    final wall = data['wall'];
    if (wall is! Map) throw WallException('这面墙不存在，或者服务端出错了');
    return Wall.fromJson(wall);
  }

  /// 发一条留言。
  Future<Wall> postNote({
    required String pin,
    required String uid,
    required String nick,
    required String text,
    required int color,
  }) async {
    final data = await _post('$_base/api/wall?pin=$pin', {
      'uid': uid,
      'nick': nick,
      'text': text,
      'color': '#${(color & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
    });
    return Wall.fromJson(data['wall'] as Map<String, dynamic>);
  }

  /// 给一条留言点赞。
  Future<Wall> like({required String pin, required String noteId}) async {
    final data = await _post('$_base/api/wall?pin=$pin&like=$noteId', {});
    return Wall.fromJson(data['wall'] as Map<String, dynamic>);
  }

  /// 举报一条留言。服务端累计 3 次举报会自动隐藏这条留言。
  Future<Wall> report({required String pin, required String noteId, required String uid}) async {
    final data = await _post('$_base/api/wall?pin=$pin&report=$noteId', {'uid': uid});
    return Wall.fromJson(data['wall'] as Map<String, dynamic>);
  }

  /// 大屏页面的网址（在电脑浏览器里打开）。
  Uri boardUrl(String pin) => Uri.parse('$_base/?pin=$pin');

  /// 管理面板的网址（带口令；老师用它看被举报的留言、删留言）。
  Uri adminUrl(String pin, String adminKey) =>
      Uri.parse('$_base/?pin=$pin&admin=$adminKey');

  Future<Map<String, dynamic>> _get(String url) async {
    final response = await _client
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 15));
    return _unwrap(response);
  }

  Future<Map<String, dynamic>> _post(String url, Map<String, Object?> body) async {
    final response = await _client
        .post(
          Uri.parse(url),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    return _unwrap(response);
  }

  static Map<String, dynamic> _unwrap(http.Response response) {
    Map<String, dynamic> data = {};
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) data = decoded;
    } on FormatException {
      // 不是 JSON，按状态码报错。
    }
    if (response.statusCode != 200) {
      throw WallException(
        data['error'] as String? ?? '服务端返回了 ${response.statusCode}',
      );
    }
    return data;
  }

  void dispose() => _client.close();
}
