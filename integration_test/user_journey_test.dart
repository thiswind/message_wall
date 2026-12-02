// 用户旅程级集成测试：不打真实网络，接口请求全部走 MockClient。
//
// 用法：flutter test integration_test/user_journey_test.dart -d <设备>
//
// 覆盖：加入页三个按钮 → 输墙号加入 → 新建一面墙 → 发留言 → 设置页 → 关于页 → 没填地址的引导。
// 不测：扫码路径（MobileScanner 需要真摄像头，模拟器上拿不到画面）。
// 注意：墙页有 3 秒一次的轮询 Timer，pumpAndSettle 会超时，一律用 pump(Duration)。

import 'dart:convert';

import 'package:flutter/material.dart';import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:message_wall/api/http_overrides.dart';
import 'package:message_wall/api/prefs.dart';
import 'package:message_wall/main.dart';
import 'package:message_wall/pages/about_page.dart';
import 'package:message_wall/pages/join_page.dart';
import 'package:message_wall/pages/profile_page.dart';
import 'package:message_wall/pages/wall_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _wall(String pin, List<Map<String, dynamic>> notes) => {
      'pin': pin,
      'createdAt': 0,
      'notes': notes,
    };

Map<String, dynamic> _note(String id, String text, {String nick = '张三', String uid = 'u_zhang'}) => {
      'id': id,
      'uid': uid,
      'nick': nick,
      'color': '#E8853D',
      'text': text,
      'likes': 0,
      'at': 0,
    };

/// 模拟接口返回。body 必须用 utf-8 字节 + 显式 charset，`http.Response(text)` 默认按 latin1 编码，中文会炸。
http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

final List<http.Request> _requests = [];

http.Client _mockClient() => MockClient((request) async {
  _requests.add(request);
  if (request.method == 'GET' && request.url.path == '/api/wall' && request.url.queryParameters['pin'] == null) {
    // 新建一面墙（GET /api/wall，不带 pin；带 pin 的查询在下面）
    return _json({'pin': '5678', 'joinUrl': 'https://example.com/?pin=5678', 'adminKey': 'k9k9k9k9'});
  }
  if (request.method == 'GET' && request.url.queryParameters['pin'] == '1234') {
    return _json({
      'wall': _wall('1234', [_note('n1', '测试留言')]),
    });
  }
  if (request.method == 'GET' && request.url.queryParameters['pin'] == '5678') {
    return _json({'wall': _wall('5678', [])});
  }
  if (request.method == 'GET' && request.url.queryParameters['pin'] == '4321') {
    // 墙 4321：一条张三的留言，供"举报 / 屏蔽"用例用
    return _json({'wall': _wall('4321', [_note('n9', '一条可以举报的留言')])});
  }
  if (request.method == 'GET') {
    return _json({'error': 'wall not found'}, 404);
  }
  if (request.method == 'POST') {
    final pin = request.url.queryParameters['pin'];
    if (request.url.queryParameters.containsKey('report')) {
      return _json({'wall': _wall(pin ?? '', [_note('n9', '一条可以举报的留言')])});
    }
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    final before = pin == '5678' ? <Map<String, dynamic>>[] : [_note('n1', '测试留言')];
    return _json({
      'wall': _wall(pin ?? '', [
        ...before,
        _note('n2', body['text'] as String, nick: body['nick'] as String, uid: body['uid'] as String? ?? ''),
      ]),
    });
  }
  return _json({}, 404);
});

/// 页面级的竖向滚动列表。TextField 内部也是 Scrollable（横向），要排除掉，
/// 否则 scrollUntilVisible 会在输入框里滚文字。
final _pageScrollable = find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

Future<void> _boot(WidgetTester tester, {String? serverUrl}) async {
  if (serverUrl != null) {
    SharedPreferences.setMockInitialValues({Prefs.serverKey: serverUrl});
  }
  final prefs = await Prefs.load();
  runAppForTest(prefs: prefs);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

/// 推进虚拟时钟直到 [finder] 出现，避免 pumpAndSettle 撞上墙页的轮询 Timer。
Future<void> _pumpUntil(WidgetTester tester, Finder finder, {int rounds = 10}) async {
  for (var i = 0; i < rounds && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  expect(finder, findsWidgets);
}

/// 收起 enterText 带出来的软键盘，否则下面的按钮会被顶出视口、点不中。
/// （testTextInput.hide() 在模拟器上的 LiveTestWidgetsFlutterBinding 下不可用，直接 unfocus。）
Future<void> _hideKeyboard(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump(const Duration(milliseconds: 300));
}

/// 断言控件完整落在屏幕内。
void _expectOnScreen(WidgetTester tester, Finder finder) {
  final rect = tester.getRect(finder);
  final screen = Offset(
    tester.view.physicalSize.width / tester.view.devicePixelRatio,
    tester.view.physicalSize.height / tester.view.devicePixelRatio,
  );
  expect(rect.left, greaterThanOrEqualTo(0));
  expect(rect.top, greaterThanOrEqualTo(0));
  expect(rect.right, lessThanOrEqualTo(screen.dx));
  expect(rect.bottom, lessThanOrEqualTo(screen.dy));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _requests.clear();
    overrideClient = _mockClient();
  });

  tearDown(() {
    overrideClient = null;
  });

  testWidgets('1 加入页三个按钮都在屏幕内', (tester) async {
    await _boot(tester);
    expect(find.byType(JoinPage), findsOneWidget);
    _expectOnScreen(tester, find.widgetWithText(FilledButton, '加入这面墙'));
    _expectOnScreen(tester, find.widgetWithText(OutlinedButton, '新建一面墙'));
    _expectOnScreen(tester, find.widgetWithText(OutlinedButton, '扫码加入'));
  });

  testWidgets('2 输墙号 1234 加入，看到墙上的留言', (tester) async {
    await _boot(tester);
    await tester.enterText(find.byType(TextField).first, '1234');
    await _hideKeyboard(tester);
    await tester.tap(find.text('加入这面墙'));
    await _pumpUntil(tester, find.byType(WallPage));
    await _pumpUntil(tester, find.text('测试留言'));
    expect(find.textContaining('墙号 1234'), findsOneWidget);
    expect(find.text('张三'), findsOneWidget);
  });

  testWidgets('3 新建一面墙，拿到 5678，墙上还空着', (tester) async {
    await _boot(tester);
    await tester.tap(find.text('新建一面墙'));
    await _pumpUntil(tester, find.byType(WallPage));
    await _pumpUntil(tester, find.text('还没人留言'));
    expect(find.textContaining('墙号 5678'), findsOneWidget);
    final prefs = await Prefs.load();
    expect(prefs.lastPin, '5678');
  });

  testWidgets('4 发一条留言，新留言出现在墙上', (tester) async {
    await _boot(tester);
    await tester.tap(find.text('新建一面墙'));
    await _pumpUntil(tester, find.byType(WallPage));
    await _pumpUntil(tester, find.text('还没人留言'));
    await tester.enterText(find.byType(TextField).first, '老师好');
    await _hideKeyboard(tester);
    await tester.tap(find.byTooltip('发送'));
    // 等 POST 回来、便签卡出现（输入框里此刻也是「老师好」，不能拿文本当墙刷新的信号）
    await _pumpUntil(tester, find.byType(NoteCard));
    expect(find.text('老师好'), findsOneWidget);
    // 没填昵称时页面用「同学」作为昵称发出去
    expect(find.text('同学'), findsOneWidget);
    expect(find.text('还没人留言'), findsNothing);
    expect(find.textContaining('墙号 5678 · 1 条'), findsOneWidget);
  });

  testWidgets('5 设置页：地址预填、能恢复默认、底部进关于页', (tester) async {
    await _boot(tester);
    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePage), findsOneWidget);
    expect(find.text(Prefs.kDefaultServerUrl), findsOneWidget);
    expect(find.byTooltip('恢复默认地址'), findsOneWidget);

    // 把地址改掉再恢复默认，验证按钮真的工作
    await tester.enterText(find.byType(TextField).first, 'https://other.example.com');
    await _hideKeyboard(tester);
    await tester.pump();
    await tester.tap(find.byTooltip('恢复默认地址'));
    await tester.pump();
    expect(find.text(Prefs.kDefaultServerUrl), findsOneWidget);

    await tester.scrollUntilVisible(find.text('关于留言墙'), 200, scrollable: _pageScrollable);
    await tester.tap(find.text('关于留言墙'));
    await tester.pumpAndSettle();
    expect(find.byType(AboutPage), findsOneWidget);
    expect(find.textContaining('版本'), findsWidgets);
    expect(find.text('源代码'), findsOneWidget);
  });

  testWidgets('7 举报：长按留言 → 举报，发出 report 请求', (tester) async {
    await _boot(tester);
    await tester.enterText(find.byType(TextField).first, '4321');
    await _hideKeyboard(tester);
    await tester.tap(find.text('加入这面墙'));
    await _pumpUntil(tester, find.text('一条可以举报的留言'));

    await tester.longPress(find.text('一条可以举报的留言'));
    await tester.pumpAndSettle();
    expect(find.text('举报这条留言'), findsOneWidget);
    expect(find.text('屏蔽此人'), findsOneWidget);
    await tester.tap(find.text('举报这条留言'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    final report = _requests.where((r) => r.method == 'POST' && r.url.queryParameters.containsKey('report'));
    expect(report.length, 1);
    expect(report.first.url.queryParameters['report'], 'n9');
    expect(report.first.url.queryParameters['pin'], '4321');
    expect(find.textContaining('已举报'), findsOneWidget);
  });

  testWidgets('8 屏蔽：长按留言 → 屏蔽此人，这条留言从这台手机上消失', (tester) async {
    await _boot(tester);
    await tester.enterText(find.byType(TextField).first, '4321');
    await _hideKeyboard(tester);
    await tester.tap(find.text('加入这面墙'));
    await _pumpUntil(tester, find.text('一条可以举报的留言'));

    await tester.longPress(find.text('一条可以举报的留言'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('屏蔽此人'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('一条可以举报的留言'), findsNothing);
    expect(find.textContaining('已屏蔽'), findsOneWidget);

    final prefs = await Prefs.load();
    expect(prefs.isBlocked('u_zhang'), isTrue);
    // 屏蔽是本地动作：不该有任何 POST
    expect(_requests.where((r) => r.method == 'POST'), isEmpty);
  });

  testWidgets('9 过滤：含敏感词的留言当场被拒，不发请求', (tester) async {
    await _boot(tester);
    await tester.tap(find.text('新建一面墙'));
    await _pumpUntil(tester, find.byType(WallPage));
    await _pumpUntil(tester, find.text('还没人留言'));
    final postsBefore = _requests.where((r) => r.method == 'POST').length;

    await tester.enterText(find.byType(TextField).first, '你这个傻 逼');
    await _hideKeyboard(tester);
    await tester.tap(find.byTooltip('发送'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('发不出去'), findsOneWidget);
    expect(_requests.where((r) => r.method == 'POST').length, postsBefore);
  });

  testWidgets('10 发留言带匿名 uid；新建的墙记下了管理口令', (tester) async {
    await _boot(tester);
    await tester.tap(find.text('新建一面墙'));
    await _pumpUntil(tester, find.byType(WallPage));
    await _pumpUntil(tester, find.text('还没人留言'));
    await tester.enterText(find.byType(TextField).first, '带身份的留言');
    await _hideKeyboard(tester);
    await tester.tap(find.byTooltip('发送'));
    await _pumpUntil(tester, find.byType(NoteCard));

    final post = _requests.lastWhere((r) => r.method == 'POST' && !r.url.queryParameters.containsKey('report'));
    final body = jsonDecode(post.body) as Map<String, dynamic>;
    expect((body['uid'] as String).length, 8);
    expect(find.text('（我）'), findsOneWidget);

    final prefs = await Prefs.load();
    expect(prefs.adminKeyFor('5678'), 'k9k9k9k9');
  });

  testWidgets('11 大屏面板（带管理链接）：内容不溢出', (tester) async {
    // 建过墙的手机点"大屏"会多出管理面板区块；曾经把 bottom sheet 撑爆（溢出 74px）。
    SharedPreferences.setMockInitialValues({'admin_1234': 'k9k9k9k9'});
    overrideClient = _mockClient();
    final prefs = await Prefs.load();
    runAppForTest(prefs: prefs);
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, '1234');
    await _hideKeyboard(tester);
    await tester.tap(find.text('加入这面墙'));
    await _pumpUntil(tester, find.text('测试留言'));
    await tester.tap(find.byTooltip('大屏'));
    await tester.pumpAndSettle();
    expect(find.text('管理面板'), findsOneWidget);
    expect(find.text('复制管理链接'), findsOneWidget);
    // 滚到底，确认最后一块也能完整显示（overflow 会直接抛异常让测试失败）
    await tester.drag(find.byType(SingleChildScrollView).last, const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('复制管理链接').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('6 没填服务端地址：提示去设置', (tester) async {
    await _boot(tester, serverUrl: '');
    expect(find.text('先填服务端地址'), findsOneWidget);
    expect(find.text('加入这面墙'), findsNothing);
    await tester.tap(find.text('去设置'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePage), findsOneWidget);
  });
}
