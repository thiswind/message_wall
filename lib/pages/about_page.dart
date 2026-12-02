import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme.dart';
import '../widgets/common.dart';

const kRepoUrl = 'https://github.com/thiswind/message_wall';

/// 关于页：版本、外观、开源地址、许可。
class AboutPage extends StatefulWidget {
  const AboutPage({
    super.key,
    required this.themeMode,
    required this.onThemeChanged,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  String _version = '';

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) setState(() => _version = '${info.version} (${info.buildNumber})');
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = WallPalette.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('关于', style: WallText.headline)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Center(
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Image.asset('assets/icon/app_icon.png', width: 88, height: 88),
                ),
                gap12,
                Text('留言墙', style: WallText.title.copyWith(color: p.ink)),
                gap4,
                Text(_version.isEmpty ? '版本读取中' : '版本 $_version',
                    style: WallText.callout.copyWith(color: p.inkSoft)),
              ],
            ),
          ),
          gap32,
          const SectionLabel('外观'),
          gap8,
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (mode, label, icon) in const [
                  (ThemeMode.system, '跟随系统', Icons.brightness_auto_outlined),
                  (ThemeMode.light, '浅色', Icons.light_mode_outlined),
                  (ThemeMode.dark, '深色', Icons.dark_mode_outlined),
                ])
                  ListTile(
                    leading: Icon(icon, color: p.accent),
                    title: Text(label, style: WallText.body.copyWith(color: p.ink)),
                    trailing: widget.themeMode == mode
                        ? Icon(Icons.check_rounded, color: p.accent)
                        : null,
                    onTap: () => widget.onThemeChanged(mode),
                  ),
              ],
            ),
          ),
          gap24,
          const SectionLabel('项目'),
          gap8,
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.code_rounded),
                  title: Text('源代码', style: WallText.body.copyWith(color: p.ink)),
                  subtitle: Text(kRepoUrl, style: WallText.caption.copyWith(color: p.inkSoft)),
                  trailing: Icon(Icons.open_in_new_rounded, size: 18, color: p.inkSoft),
                  onTap: () => launchUrl(Uri.parse(kRepoUrl)),
                ),
                Divider(height: 1, indent: 16, endIndent: 16, color: p.line),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: Text('开源许可', style: WallText.body.copyWith(color: p.ink)),
                  subtitle: Text('MIT License', style: WallText.caption.copyWith(color: p.inkSoft)),
                ),
              ],
            ),
          ),
          gap24,
          const SectionLabel('隐私'),
          gap8,
          Panel(
            padding: const EdgeInsets.all(16),
            child: Text(
              '· 不需要注册账号，App 里没有广告、统计或第三方追踪 SDK。\n'
              '· 你发的留言（昵称、文字、颜色）保存在服务端，所有加入同一面墙的人都能看到——请勿在留言里写个人信息。\n'
              '· 昵称、颜色、服务端地址、最近加入的墙号只保存在这台手机的本地存储里。\n'
              '· 相机权限只用于扫描加入二维码。\n'
              '· 完整隐私政策见仓库 README 的「隐私政策」链接。\n'
              '· 联系我们：thiswind@vip.qq.com',
              style: WallText.caption.copyWith(color: p.inkSoft, height: 1.6),
            ),
          ),
          gap24,
          Text(
            '这是一个教学示例：手机扫码加入一面墙发留言，网页大屏实时滚动。'
            '客户端-服务器结构，服务端代码也在仓库里。',
            style: WallText.caption.copyWith(color: p.inkSoft, height: 1.5),
          ),
        ],
      ),
    );
  }
}
