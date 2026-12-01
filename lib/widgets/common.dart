import 'package:flutter/material.dart';

import '../theme.dart';

const gap4 = SizedBox(height: 4);
const gap8 = SizedBox(height: 8);
const gap12 = SizedBox(height: 12);
const gap16 = SizedBox(height: 16);
const gap24 = SizedBox(height: 24);
const gap32 = SizedBox(height: 32);

/// 圆角卡片（圆角 20），页面里的内容块都用它。
///
/// 内部带一层透明 Material：这样放在里面的 ListTile 的水波纹才画得出来
/// （否则会被卡片的背景色盖住，Flutter 会报断言）。
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = WallPalette.of(context);
    final radius = BorderRadius.circular(20);
    return Container(
      decoration: BoxDecoration(
        color: color ?? p.card,
        borderRadius: radius,
        border: Border.all(color: p.line),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          color: Colors.transparent,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// 一条错误提示。
class ErrorNote extends StatelessWidget {
  const ErrorNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = WallPalette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.dangerWash,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 14, height: 1.45, color: p.danger),
      ),
    );
  }
}

/// 页面标题下的一句说明。
class Lede extends StatelessWidget {
  const Lede(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = WallPalette.of(context);
    return Text(text, style: WallText.callout.copyWith(color: p.inkSoft));
  }
}

/// 小节标题。
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = WallPalette.of(context);
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        color: p.inkSoft,
      ),
    );
  }
}
