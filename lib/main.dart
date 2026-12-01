import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api/http_overrides.dart';
import 'api/prefs.dart';
import 'api/wall_api.dart';
import 'pages/join_page.dart';
import 'pages/profile_page.dart';
import 'pages/wall_page.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await Prefs.load();
  // 演示模式：--dart-define=DEMO_TOUR=1 时启动后自动切换页面，用来在真机/模拟器上截图。
  // 服务端地址和墙号也可以用 DEMO_SERVER / DEMO_PIN 传入，截图时不用手动输入。
  const tour = bool.fromEnvironment('DEMO_TOUR');
  const demoServer = String.fromEnvironment('DEMO_SERVER');
  const demoPin = String.fromEnvironment('DEMO_PIN');
  if (demoServer.isNotEmpty) await prefs.setServerUrl(demoServer);
  if (demoPin.isNotEmpty) await prefs.setLastPin(demoPin);
  if (demoPin.isNotEmpty) await prefs.setNick('胡矿');
  final mode = await loadThemeMode();
  runApp(WallApp(prefs: prefs, demoTour: tour, themeMode: mode));
}

/// 测试入口：跳过 main() 里的异步加载，直接用给定的偏好把 App 拉起来。
/// [prefs] 由测试方先 SharedPreferences.setMockInitialValues 再 Prefs.load() 得到。
void runAppForTest({required Prefs prefs, ThemeMode themeMode = ThemeMode.system}) {
  runApp(
    WallApp(
      prefs: prefs,
      demoTour: false,
      themeMode: themeMode,
    ),
  );
}

/// 外观设置存在这台手机上：'system' / 'light' / 'dark'。
const kThemeModeKey = 'theme_mode';

Future<ThemeMode> loadThemeMode() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(kThemeModeKey);
  return ThemeMode.values.firstWhere((m) => m.name == raw, orElse: () => ThemeMode.system);
}

Future<void> saveThemeMode(ThemeMode mode) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(kThemeModeKey, mode.name);
}

/// 「留言墙」：手机端。服务端在 server/ 目录，可以部署到任何地方。
class WallApp extends StatefulWidget {
  const WallApp({
    super.key,
    required this.prefs,
    this.demoTour = false,
    this.themeMode = ThemeMode.system,
  });

  final Prefs prefs;

  /// 可选：启动后自动切换页面（只为截图用）。
  final bool demoTour;

  final ThemeMode themeMode;

  @override
  State<WallApp> createState() => _WallAppState();
}

class _WallAppState extends State<WallApp> {
  late ThemeMode _mode = widget.themeMode;

  void _onThemeChanged(ThemeMode mode) {
    setState(() => _mode = mode);
    saveThemeMode(mode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '留言墙',
      debugShowCheckedModeBanner: false,
      theme: buildWallTheme(Brightness.light),
      darkTheme: buildWallTheme(Brightness.dark),
      themeMode: _mode,
      home: Root(
        prefs: widget.prefs,
        demoTour: widget.demoTour,
        themeMode: _mode,
        onThemeChanged: _onThemeChanged,
      ),
    );
  }
}

/// 根页面：根据状态决定显示加入页还是墙页。
class Root extends StatefulWidget {
  const Root({
    super.key,
    required this.prefs,
    this.demoTour = false,
    this.themeMode = ThemeMode.system,
    this.onThemeChanged,
  });

  final Prefs prefs;
  final bool demoTour;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode>? onThemeChanged;

  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  String? _pin;
  Timer? _tourTimer;

  @override
  void initState() {
    super.initState();
    if (widget.demoTour) {
      // 演示巡游：加入页 4 秒后进墙页，再过 6 秒回到加入页，循环。
      _tourTimer = Timer.periodic(const Duration(seconds: 10), (_) {
        if (!mounted) return;
        setState(() => _pin = _pin == null ? (widget.prefs.lastPin.isEmpty ? null : widget.prefs.lastPin) : null);
      });
      Future<void>.delayed(const Duration(seconds: 4), () {
        if (mounted && _pin == null && widget.prefs.lastPin.isNotEmpty) {
          setState(() => _pin = widget.prefs.lastPin);
        }
      });
    }
  }

  @override
  void dispose() {
    _tourTimer?.cancel();
    super.dispose();
  }

  Prefs get _prefs => widget.prefs;

  WallApi get _api => WallApi(serverUrl: _prefs.serverUrl, client: makeClient());

  @override
  Widget build(BuildContext context) {
    final pin = _pin;
    if (pin == null) {
      return JoinPage(
        prefs: _prefs,
        api: _api,
        onJoined: (p) => setState(() => _pin = p),
        onPrefsChanged: _openProfile,
      );
    }
    return WallPage(
      pin: pin,
      prefs: _prefs,
      api: _api,
      onLeave: () => setState(() => _pin = null),
      onOpenProfile: _openProfile,
    );
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfilePage(
          prefs: _prefs,
          onChanged: () => setState(() {}),
          themeMode: widget.themeMode,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),
    );
  }
}
