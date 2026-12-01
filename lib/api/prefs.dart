import 'package:shared_preferences/shared_preferences.dart';

/// 记在这台手机上的几样东西：服务端地址、昵称、颜色、最近加入的墙。
class Prefs {
  Prefs._(this._p);

  static const serverKey = 'server_url';
  static const nickKey = 'nick';
  static const colorKey = 'color';
  static const pinKey = 'last_pin';

  /// 出厂预填的服务端地址（已上线的课堂演示服务）。设置页可以改，也可以一键恢复。
  static const kDefaultServerUrl = 'https://wall.mapp-2026f.dev-learn-hub.me';

  final SharedPreferences _p;

  static Future<Prefs> load() async => Prefs._(await SharedPreferences.getInstance());

  String get serverUrl => _p.getString(serverKey) ?? kDefaultServerUrl;
  String get nick => _p.getString(nickKey) ?? '';
  int get color => _p.getInt(colorKey) ?? 0xFFE8853D;
  String get lastPin => _p.getString(pinKey) ?? '';

  /// 用户是否把服务端地址改成了别的（没改过就是 false）。
  bool get hasCustomServer => _p.getString(serverKey) != null && serverUrl != kDefaultServerUrl;

  Future<void> setServerUrl(String v) => _p.setString(serverKey, v.trim());
  Future<void> setNick(String v) => _p.setString(nickKey, v.trim());
  Future<void> setColor(int v) => _p.setInt(colorKey, v);
  Future<void> setLastPin(String v) => _p.setString(pinKey, v);
}
