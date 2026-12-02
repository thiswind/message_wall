import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:message_wall/api/wall_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response ok(Object body) => http.Response.bytes(utf8.encode(jsonEncode(body)), 200);

void main() {
  group('解析', () {
    test('留言与颜色', () {
      final note = Note.fromJson({
        'id': 'a1',
        'nick': '胡矿',
        'text': '你好',
        'color': '#3FA796',
        'likes': 2,
        'at': 1700000000000,
      });
      expect(note.nick, '胡矿');
      expect(note.color, 0xFF3FA796);
      expect(note.likes, 2);
    });

    test('颜色格式不对时用默认色', () {
      expect(Note.fromJson({'color': 'red'}).color, 0xFFE8853D);
      expect(Note.fromJson({}).color, 0xFFE8853D);
    });

    test('最新的排在前面', () {
      final wall = Wall.fromJson({
        'pin': '1234',
        'notes': [
          {'id': '1', 'text': '早'},
          {'id': '2', 'text': '晚'},
        ],
      });
      expect(wall.newestFirst.map((n) => n.id).toList(), ['2', '1']);
    });
  });

  group('接口', () {
    final api = WallApi(serverUrl: 'https://wall.example.com');
    test('地址结尾的斜杠会被去掉', () {
      expect(api.boardUrl('1234').toString(), 'https://wall.example.com/?pin=1234');
    });

    test('发留言时把颜色转成十六进制字符串', () async {
      late http.Request captured;
      final client = WallApi(
        serverUrl: 'https://wall.example.com',
        client: MockClient((req) async {
          captured = req;
          return ok({
            'wall': {'pin': '1234', 'notes': []}
          });
        }),
      );
      await client.postNote(pin: '1234', uid: 'abcd2345', nick: '我', text: '嗨', color: 0xFF3FA796);
      expect(captured.url.toString(), 'https://wall.example.com/api/wall?pin=1234');
      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['color'], '#3fa796');
      expect(body['text'], '嗨');
      expect(body['uid'], 'abcd2345');
      client.dispose();
    });

    test('服务端报错时抛出可读信息', () async {
      final client = WallApi(
        serverUrl: 'https://wall.example.com',
        client: MockClient((_) async => http.Response.bytes(
              utf8.encode(jsonEncode({'error': '留言不能为空'})),
              400,
            )),
      );
      await expectLater(
        client.fetchWall('1234'),
        throwsA(isA<WallException>().having((e) => e.message, 'message', '留言不能为空')),
      );
      client.dispose();
    });
  });
}
