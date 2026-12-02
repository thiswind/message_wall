// App Store 截图专用：1206×2622 槽位用，在 iPhone 18 Pro 模拟器上原生拍摄。
//
// 用法（在 message_wall/ 目录下）：
//   flutter test integration_test/appstore_shots_test.dart -d <模拟器 UDID> \
//     --dart-define=SHOT_DIR=$PWD/screenshots/appstore
//
// 不打真实服务端；墙上的留言是固定假数据，昵称用"同学 A/B/C"，不含真实人名。
// 与 README 截图的差别：多了"长按举报菜单"和"大屏面板（含管理链接）"两张，
// 给审核员看 UGC 防护（指南 1.2）确实在 App 里。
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

List<Map<String, dynamic>> _seedNotes() => [
  {
    'id': 'n1',
    'uid': 'k7w2m9xq',
    'nick': '同学 A',
    'color': '#E05B5B',
    'text': '扫码就能加入，比输网址方便多了',
    'likes': 3,
    'at': DateTime.now().millisecondsSinceEpoch - 50000,
  },
  {
    'id': 'n2',
    'uid': 'p3t8r1zd',
    'nick': '同学 B',
    'color': '#5B7FE0',
    'text': '客户端每 3 秒拉一次服务端，这就是轮询吧',
    'likes': 7,
    'at': DateTime.now().millisecondsSinceEpoch - 40000,
  },
  {
    'id': 'n3',
    'uid': 'g5c2n7vh',
    'nick': '同学 C',
    'color': '#3FA796',
    'text': '服务端只有四个接口，手机和大屏都调它',
    'likes': 1,
    'at': DateTime.now().millisecondsSinceEpoch - 30000,
  },
  {
    'id': 'n4',
    'uid': 'y9j4k2wf',
    'nick': '同学 D',
    'color': '#B36BC9',
    'text': '网页大屏和手机看到的是同一份数据',
    'likes': 0,
    'at': DateTime.now().millisecondsSinceEpoch - 20000,
  },
];

Map<String, dynamic> _wall(String pin, List<Map<String, dynamic>> notes) => {
      'wall': {
        'pin': pin,
        'createdAt': DateTime.now().millisecondsSinceEpoch - 60000,
        'notes': notes,
        'reports': <String, int>{},
      },
    };

http.Client _mockClient() => MockClient((req) async {
  final url = req.url.toString();
  final isPost = req.method == 'POST';
  final pin = RegExp(r'[?&]pin=(\d{4})').firstMatch(url)?.group(1);
  Map<String, dynamic> body = {};
  if (isPost) {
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
        'uid': sent['uid'] ?? '',
        'nick': sent['nick'] ?? '同学',
        'color': sent['color'] ?? '#E8853D',
        'text': sent['text'],
        'likes': 0,
        'at': DateTime.now().millisecondsSinceEpoch,
      });
    }
    body = _wall(pin ?? '2026', notes);
  } else if (pin == null) {
    body = {'pin': '2026', 'joinUrl': 'https://wall.example.com/?pin=2026', 'adminKey': 'demokey'};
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
    SharedPreferences.setMockInitialValues({Prefs.nickKey: '同学 E'});
    final prefs = await Prefs.load();
    runAppForTest(prefs: prefs);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
  }

  Future<void> enterWall(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField), '2026');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('加入这面墙'));
    for (var i = 0; i < 10 && find.text('扫码就能加入，比输网址方便多了').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.pump(const Duration(milliseconds: 600));
  }

  setUp(() => overrideClient = _mockClient());
  tearDown(() => overrideClient = null);

  testWidgets('appstore_01_join', (tester) async {
    await boot(tester);
    await shot('appstore_01_join');
  });

  testWidgets('appstore_02_wall', (tester) async {
    await boot(tester);
    await enterWall(tester);
    await shot('appstore_02_wall');
  });

  testWidgets('appstore_03_report_menu', (tester) async {
    await boot(tester);
    await enterWall(tester);
    // 长按第二条留言，弹出"举报 / 屏蔽"菜单
    await tester.longPress(find.text('客户端每 3 秒拉一次服务端，这就是轮询吧'));
    await tester.pumpAndSettle();
    await shot('appstore_03_report_menu');
  });

  testWidgets('appstore_04_board', (tester) async {
    SharedPreferences.setMockInitialValues({
      Prefs.nickKey: '同学 E',
      'admin_2026': 'demokey', // 这台手机"建过"这面墙，大屏面板会多出管理链接
    });
    final prefs = await Prefs.load();
    runAppForTest(prefs: prefs);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await enterWall(tester);
    await tester.tap(find.byTooltip('大屏'));
    await tester.pumpAndSettle();
    await shot('appstore_04_board');
  });

  testWidgets('appstore_05_about', (tester) async {
    await boot(tester);
    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('关于留言墙'));
    await tester.pumpAndSettle();
    await shot('appstore_05_about');
  });
}
