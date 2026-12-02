import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// 记在这台手机上的几样东西：服务端地址、昵称、颜色、最近加入的墙、匿名身份、屏蔽名单。
class Prefs {
  Prefs._(this._p);

  static const serverKey = 'server_url';
  static const nickKey = 'nick';
  static const colorKey = 'color';
  static const pinKey = 'last_pin';
  static const uidKey = 'uid';
  static const blockedKey = 'blocked';

  /// 出厂预填的服务端地址（已上线的课堂演示服务）。设置页可以改，也可以一键恢复。
  static const kDefaultServerUrl = 'https://wall.mapp-2026f.dev-learn-hub.me';

  final SharedPreferences _p;

  static Future<Prefs> load() async => Prefs._(await SharedPreferences.getInstance());

  String get serverUrl => _p.getString(serverKey) ?? kDefaultServerUrl;
  String get nick => _p.getString(nickKey) ?? '';
  int get color => _p.getInt(colorKey) ?? 0xFFE8853D;
  String get lastPin => _p.getString(pinKey) ?? '';

  /// 这台手机的匿名身份：第一次用时随机生成 8 位，之后不变。
  /// 它跟着每条留言发出去，别人就能"屏蔽此人"——这是 UGC 防护里的"屏蔽滥用用户"。
  /// 它不是账号：不含任何个人信息，换 App 数据（或重装）就换一个。
  String get uid {
    var v = _p.getString(uidKey) ?? '';
    if (v.isEmpty) {
      v = _randomUid();
      _p.setString(uidKey, v);
    }
    return v;
  }

  /// 被我屏蔽的人（uid 列表）。只存在这台手机上，别人看不见。
  List<String> get blocked => _p.getStringList(blockedKey) ?? const [];

  bool isBlocked(String uid) => blocked.contains(uid);

  Future<void> block(String uid) async =>
      _p.setStringList(blockedKey, {...blocked, uid}.toList());

  Future<void> unblock(String uid) async =>
      _p.setStringList(blockedKey, blocked.where((u) => u != uid).toList());

  /// 用户是否把服务端地址改成了别的（没改过就是 false）。
  bool get hasCustomServer => _p.getString(serverKey) != null && serverUrl != kDefaultServerUrl;

  Future<void> setServerUrl(String v) => _p.setString(serverKey, v.trim());
  Future<void> setNick(String v) => _p.setString(nickKey, v.trim());
  Future<void> setColor(int v) => _p.setInt(colorKey, v);
  Future<void> setLastPin(String v) => _p.setString(pinKey, v);

  /// 这台手机建过的墙的管理口令（一面墙一个，按墙号存）。只在"新建一面墙"时写入。
  String adminKeyFor(String pin) => _p.getString('admin_$pin') ?? '';
  Future<void> setAdminKey(String pin, String key) => _p.setString('admin_$pin', key);

  static String _randomUid() {
    const alphabet = 'abcdefghijkmnpqrstuvwxyz23456789';
    final rng = Random.secure();
    return List.generate(8, (_) => alphabet[rng.nextInt(alphabet.length)]).join();
  }
}
