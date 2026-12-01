// 连真实服务端走一遍：填地址 → 建墙 → 发留言 → 点赞 → 截图。
//
// 用法：
//   flutter test integration_test/walkthrough_test.dart -d <设备> \
//     --dart-define=SHOT_DIR=/绝对路径 --dart-define=SERVER=http://10.0.2.2:5301
// Android 模拟器访问宿主机要用 10.0.2.2。

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:message_wall/api/prefs.dart';
import 'package:message_wall/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _shotDir = String.fromEnvironment('SHOT_DIR');
const _server = String.fromEnvironment('SERVER');

Future<void> _shot(String name) async {
  if (_shotDir.isEmpty) return;
  await Future<void>.delayed(const Duration(milliseconds: 800));
  // iOS 模拟器与 Mac 共享文件系统，直接写文件；
  // Android 上这段代码在设备里跑，文件系统不共享，要用 flutter drive 的 --screenshot 参数落盘。
  final bytes = await IntegrationTestWidgetsFlutterBinding.instance.takeScreenshot(name);
  if (Platform.isIOS) {
    await File('$_shotDir/$name.png').writeAsBytes(bytes);
  }
}



void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('加入、发留言、点赞', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await Prefs.load();
    await tester.pumpWidget(WallApp(prefs: prefs));
    await tester.pump(const Duration(milliseconds: 800));
    await _shot('android_01_join_empty');

    // 设置页：填服务端地址与昵称
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await _shot('android_02_settings');
    await tester.enterText(find.byType(TextField).first, _server);
    await tester.enterText(find.byType(TextField).last, '胡矿');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    await _shot('android_03_join_ready');

    // 新建一面墙
    await tester.tap(find.text('新建一面墙'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await _shot('android_04_wall_empty');

    // 发三条留言
    for (final text in ['老师好！', '这节课有意思', '来自 Android 模拟器的问候']) {
      await tester.enterText(find.byType(TextField).first, text);
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump(const Duration(milliseconds: 900));
    }
    await tester.pump(const Duration(seconds: 1));
    await _shot('android_05_wall_notes');

    // 点赞第一条
    await tester.tap(find.byIcon(Icons.favorite_border_rounded).first);
    await tester.pump(const Duration(milliseconds: 900));
    await _shot('android_06_wall_liked');

    // 大屏说明
    await tester.tap(find.byIcon(Icons.tv_outlined));
    await tester.pumpAndSettle();
    await _shot('android_07_board_sheet');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
