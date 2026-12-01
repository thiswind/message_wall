import 'package:flutter/material.dart';

import '../api/prefs.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'about_page.dart';

/// 设置页：服务端地址、昵称、颜色、关于。
class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.prefs,
    required this.onChanged,
    this.themeMode = ThemeMode.system,
    this.onThemeChanged,
  });

  final Prefs prefs;
  final VoidCallback onChanged;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode>? onThemeChanged;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final TextEditingController _server;
  late final TextEditingController _nick;
  late int _color;

  @override
  void initState() {
    super.initState();
    _server = TextEditingController(text: widget.prefs.serverUrl);
    _nick = TextEditingController(text: widget.prefs.nick);
    _color = widget.prefs.color;
  }

  @override
  void dispose() {
    _server.dispose();
    _nick.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await widget.prefs.setServerUrl(_server.text);
    await widget.prefs.setNick(_nick.text);
    await widget.prefs.setColor(_color);
    widget.onChanged();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  /// 把输入框恢复成出厂预填的服务端地址（点保存才生效）。
  void _restoreServer() {
    setState(() => _server.text = Prefs.kDefaultServerUrl);
  }

  Future<void> _openAbout() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AboutPage(
          themeMode: widget.themeMode,
          onThemeChanged: widget.onThemeChanged ?? (_) {},
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = WallPalette.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('设置', style: WallText.headline)),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text('服务端', style: WallText.headline.copyWith(color: p.ink)),
            gap8,
            const Lede('留言存在服务器上。填上服务端地址，比如老师给的那个网址。'),
            gap16,
            TextField(
              controller: _server,
              keyboardType: TextInputType.url,
              autocorrect: false,
              style: WallText.body.copyWith(color: p.ink),
              decoration: InputDecoration(
                hintText: 'https://example.com',
                suffixIcon: IconButton(
                  tooltip: '恢复默认地址',
                  icon: const Icon(Icons.restore_rounded),
                  onPressed: _restoreServer,
                ),
              ),
            ),
            gap24,
            Text('我是谁', style: WallText.headline.copyWith(color: p.ink)),
            gap8,
            const Lede('昵称会显示在便签上，颜色是你的便签的颜色。'),
            gap16,
            TextField(
              controller: _nick,
              maxLength: 12,
              style: WallText.body.copyWith(color: p.ink),
              decoration: const InputDecoration(hintText: '昵称', counterText: ''),
            ),
            gap16,
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in WallColors.palette)
                  Semantics(
                    label: '颜色 ${WallColors.palette.indexOf(c) + 1}',
                    selected: _color == c,
                    button: true,
                    child: GestureDetector(
                      onTap: () => setState(() => _color = c),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _color == c ? p.ink : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: _color == c
                            ? const Icon(Icons.check, color: Colors.white, size: 22)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
            gap24,
            FilledButton(onPressed: _save, child: const Text('保存')),
            gap32,
            Panel(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: const Text('关于留言墙'),
                trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft),
                onTap: _openAbout,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
