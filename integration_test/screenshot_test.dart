// README 截图专用：在 iOS 模拟器里逐页渲染并落盘到 screenshots/。
//
// 用法（在 message_wall/ 目录下）：
//   flutter test integration_test/screenshot_test.dart -d <模拟器 UDID> \
//     --dart-define=SHOT_DIR=$PWD/screenshots
//
// 不打真实服务端：接口全部走 MockClient，墙上的留言是固定假数据。
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:message_wall/api/http_overrides.dart';
import 'package:message_wall/api/prefs.dart';
import 'package:message_wall/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _shotDir = String.fromEnvironment('SHOT_DIR');

const _server = 'https://wall.example.com';

List<Map<String, dynamic>> _seedNotes() => [
  {
    'id': 'n1',
    'nick': '张强',
    'color': '#E05B5B',
    'text': '扫码加入比输网址方便多了',
    'likes': 3,
    'at': DateTime.now().millisecondsSinceEpoch - 50000,
  },
  {
    'id': 'n2',
    'nick': '王芳',
    'color': '#5B7FE0',
    'text': '今天的三个例子好酷，尤其是改照片那个',
    'likes': 7,
    'at': DateTime.now().millisecondsSinceEpoch - 40000,
  },
  {
    'id': 'n3',
    'nick': '李明',
    'color': '#3FA796',
    'text': '老师，Flutter 调大模型那一段没听清，能再讲一遍吗',
    'likes': 1,
    'at': DateTime.now().millisecondsSinceEpoch - 30000,
  },
  {
    'id': 'n4',
    'nick': '赵雪',
    'color': '#B36BC9',
    'text': '轮询每 3 秒一次，会不会很费电',
    'likes': 0,
    'at': DateTime.now().millisecondsSinceEpoch - 20000,
  },
  {
    'id': 'n5',
    'nick': '陈晨',
    'color': '#D9A521',
    'text': '大屏投出来效果很好',
    'likes': 2,
    'at': DateTime.now().millisecondsSinceEpoch - 10000,
  },
];

Map<String, dynamic> _wall(String pin, List<Map<String, dynamic>> notes) => {
      'wall': {
        'pin': pin,
        'createdAt': DateTime.now().millisecondsSinceEpoch - 60000,
        'notes': notes,
      },
    };

http.Client _mockClient() => MockClient((req) async {
  final url = req.url.toString();
  final isPost = req.method == 'POST';
  final pin = RegExp(r'[?&]pin=(\d{4})').firstMatch(url)?.group(1);
  Map<String, dynamic> body = {};
  if (isPost) {
    // 发留言 / 点赞：返回带新留言的墙
    final sent = jsonDecode(req.bodyBytes.isEmpty ? '{}' : utf8.decode(req.bodyBytes)) as Map;
    final notes = [..._seedNotes()];
    if (url.contains('like=')) {
      final id = RegExp(r'like=([^&]+)').firstMatch(url)?.group(1);
      for (final n in notes) {
        if (n['id'] == id) n['likes'] = (n['likes'] as int) + 1;
      }
    } else if ((sent['text'] as String? ?? '').isNotEmpty) {
      notes.insert(0, {
        'id': 'n_new',
        'nick': sent['nick'] ?? '同学',
        'color': sent['color'] ?? '#E8853D',
        'text': sent['text'],
        'likes': 0,
        'at': DateTime.now().millisecondsSinceEpoch,
      });
    }
    body = _wall(pin ?? '2026', notes);
  } else if (pin == null) {
    // 新建一面墙
    body = {'pin': '2026', 'joinUrl': '$_server/?pin=2026'};
  } else if (pin == '9999') {
    // 空墙
    body = _wall('9999', []);
  } else {
    body = _wall(pin, _seedNotes());
  }
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    200,
    headers: {'content-type': 'application/json'},
  );
});

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> shot(String name) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final bytes = await binding.takeScreenshot(name);
    await File('$_shotDir/$name.png').writeAsBytes(bytes);
    // ignore: avoid_print
    print('shot $name');
  }

  Future<void> boot(WidgetTester tester) async {
    // 不预设 serverUrl，让它走出厂默认的线上地址，截图里显示的就是真实地址。
    SharedPreferences.setMockInitialValues({Prefs.nickKey: '胡矿'});
    final prefs = await Prefs.load();
    runAppForTest(prefs: prefs);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
  }

  Future<void> pumpUntil(WidgetTester tester, Finder finder, {int rounds = 10}) async {
    for (var i = 0; i < rounds && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  setUp(() => overrideClient = _mockClient());
  tearDown(() => overrideClient = null);

  testWidgets('加入页', (tester) async {
    await boot(tester);
    await shot('ios_01_join');
  });

  testWidgets('墙页：有留言', (tester) async {
    await boot(tester);
    await tester.enterText(find.byType(TextField), '2026');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('加入这面墙'));
    await pumpUntil(tester, find.text('扫码加入比输网址方便多了'));
    await tester.pump(const Duration(milliseconds: 600));
    await shot('ios_02_wall');
  });

  testWidgets('墙页：空墙', (tester) async {
    await boot(tester);
    await tester.enterText(find.byType(TextField), '9999');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('加入这面墙'));
    await pumpUntil(tester, find.byType(TextField));
    await tester.pump(const Duration(milliseconds: 600));
    await shot('ios_03_wall_empty');
  });

  testWidgets('设置页', (tester) async {
    await boot(tester);
    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    await shot('ios_04_settings');
  });

  testWidgets('关于页', (tester) async {
    await boot(tester);
    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('关于留言墙'));
    await tester.pumpAndSettle();
    await shot('ios_05_about');
  });

  testWidgets('深色模式：墙页', (tester) async {
    SharedPreferences.setMockInitialValues({Prefs.nickKey: '胡矿'});
    final prefs = await Prefs.load();
    runAppForTest(prefs: prefs, themeMode: ThemeMode.dark);
    await tester.pump();
    await tester.enterText(find.byType(TextField), '2026');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('加入这面墙'));
    await pumpUntil(tester, find.text('扫码加入比输网址方便多了'));
    await tester.pump(const Duration(milliseconds: 600));
    await shot('ios_06_wall_dark');
  });
}
