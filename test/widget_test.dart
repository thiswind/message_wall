import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_wall/api/prefs.dart';
import 'package:message_wall/main.dart';
import 'package:message_wall/pages/profile_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 注意：v1.1.0 起服务端地址出厂预填（Prefs.kDefaultServerUrl），
// 所以"什么都没存"≠"没填地址"。这两种状态下面各测一次。
void main() {
  testWidgets('什么都没存时用预填地址，直接显示加入卡', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await Prefs.load();
    expect(prefs.serverUrl, Prefs.kDefaultServerUrl);
    expect(prefs.hasCustomServer, isFalse);
    await tester.pumpWidget(WallApp(prefs: prefs));
    await tester.pump();
    expect(find.text('加入这面墙'), findsOneWidget);
    expect(find.text('先填服务端地址'), findsNothing);
  });

  testWidgets('把地址清空后显示引导，点「去设置」能进设置页', (tester) async {
    // 显式表达"用户没填地址"的意图：存一个空串。
    SharedPreferences.setMockInitialValues({Prefs.serverKey: ''});
    final prefs = await Prefs.load();
    expect(prefs.serverUrl, isEmpty);
    await tester.pumpWidget(WallApp(prefs: prefs));
    await tester.pump();
    expect(find.text('先填服务端地址'), findsOneWidget);
    await tester.tap(find.text('去设置'));
    await tester.pumpAndSettle();
    expect(find.text('服务端'), findsOneWidget);
  });

  test('改过地址算 hasCustomServer，改回默认就不算', () async {
    SharedPreferences.setMockInitialValues({Prefs.serverKey: 'https://other.example.com'});
    var prefs = await Prefs.load();
    expect(prefs.hasCustomServer, isTrue);
    await prefs.setServerUrl(Prefs.kDefaultServerUrl);
    prefs = await Prefs.load();
    expect(prefs.hasCustomServer, isFalse);
  });

  testWidgets('设置页能把地址恢复成默认', (tester) async {
    SharedPreferences.setMockInitialValues({Prefs.serverKey: 'https://other.example.com'});
    final prefs = await Prefs.load();
    await tester.pumpWidget(MaterialApp(home: ProfilePage(prefs: prefs, onChanged: () {})));
    await tester.pumpAndSettle();
    expect(find.text('https://other.example.com'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.restore_rounded));
    await tester.pump();
    expect(find.text(Prefs.kDefaultServerUrl), findsOneWidget);
  });

  testWidgets('设置页底部有「关于」入口，能进关于页', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await Prefs.load();
    await tester.pumpWidget(MaterialApp(home: ProfilePage(prefs: prefs, onChanged: () {})));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('关于留言墙'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('关于留言墙'));
    await tester.pumpAndSettle();
    expect(find.text('开源许可'), findsOneWidget);
  });
}
