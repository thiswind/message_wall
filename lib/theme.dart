import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 「留言墙」的视觉语言：教室后墙的软木板——暖、纸、图钉。
///
/// 和「看唱改」的青绿工具风刻意区分：这里更像一面贴满便签的软木板。
abstract final class WallColors {
  /// 昵称色块可选的颜色（便签左侧色条），与主题无关、深浅色共用。
  static const palette = <int>[
    0xFFE8853D, // 琥珀
    0xFF3FA796, // 青绿
    0xFFE05B5B, // 砖红
    0xFF5B7FE0, // 靛蓝
    0xFFB36BC9, // 紫藤
    0xFFD9A521, // 芥黄
  ];
}

/// 一组随主题变化的颜色，页面里通过 `WallPalette.of(context)` 取。
///
/// 浅色是设计稿 token：primary #E8853D / primary.deep #D96F2B / 砖红 #8C3B1E /
/// paper #F3EDE2 / ink #2B2118 / ink.secondary #7A6A5A / line #E6DCCB / card #FFFDF8。
/// 深色按同一套明度关系自定，整体仍是暖色，背景 #1E1813。
class WallPalette {
  const WallPalette({
    required this.ink,
    required this.inkSoft,
    required this.paper,
    required this.card,
    required this.line,
    required this.accent,
    required this.accentDeep,
    required this.accentWash,
    required this.brick,
    required this.danger,
    required this.dangerWash,
  });

  final Color ink;
  final Color inkSoft;
  final Color paper;
  final Color card;
  final Color line;
  final Color accent;

  /// primary.deep：主按钮按下时的颜色。
  final Color accentDeep;
  final Color accentWash;
  final Color brick;
  final Color danger;
  final Color dangerWash;

  static const light = WallPalette(
    ink: Color(0xFF2B2118),
    inkSoft: Color(0xFF7A6A5A),
    paper: Color(0xFFF3EDE2),
    card: Color(0xFFFFFDF8),
    line: Color(0xFFE6DCCB),
    accent: Color(0xFFE8853D),
    accentDeep: Color(0xFFD96F2B),
    accentWash: Color(0xFFFBEADB),
    brick: Color(0xFF8C3B1E),
    danger: Color(0xFFB3261E),
    dangerWash: Color(0xFFFBEDEB),
  );

  static const dark = WallPalette(
    ink: Color(0xFFEFE6D8),
    inkSoft: Color(0xFFA89682),
    paper: Color(0xFF1E1813),
    card: Color(0xFF2A221B),
    line: Color(0xFF3D322A),
    accent: Color(0xFFF0A060),
    accentDeep: Color(0xFFE08A48),
    accentWash: Color(0xFF3A2818),
    brick: Color(0xFFE0785A),
    danger: Color(0xFFF2B8B5),
    dangerWash: Color(0xFF3A1F1D),
  );

  static WallPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// 字号层级。全部不写死，让系统的文字缩放设置能生效（TextScaleFactor）。
abstract final class WallText {
  static const display = TextStyle(fontSize: 32, fontWeight: FontWeight.w700, height: 1.15);
  static const title = TextStyle(fontSize: 24, fontWeight: FontWeight.w600, height: 1.25);
  static const headline = TextStyle(fontSize: 18, fontWeight: FontWeight.w600, height: 1.3);
  static const body = TextStyle(fontSize: 16, height: 1.55);
  static const callout = TextStyle(fontSize: 15, height: 1.5);
  static const caption = TextStyle(fontSize: 13, height: 1.4);
}

ThemeData buildWallTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final p = dark ? WallPalette.dark : WallPalette.light;
  final base = ThemeData(useMaterial3: true, brightness: brightness);
  final scheme = ColorScheme.fromSeed(
    seedColor: p.accent,
    brightness: brightness,
    surface: p.paper,
  ).copyWith(
    primary: p.accent,
    onPrimary: dark ? const Color(0xFF1E1813) : Colors.white,
    error: p.danger,
    outline: p.line,
  );

  final textTheme = base.textTheme
      .apply(bodyColor: p.ink, displayColor: p.ink)
      .copyWith(
        displaySmall: WallText.display.copyWith(color: p.ink),
        titleLarge: WallText.title.copyWith(color: p.ink),
        titleMedium: WallText.headline.copyWith(color: p.ink),
        bodyLarge: WallText.body.copyWith(color: p.ink),
        bodyMedium: WallText.callout.copyWith(color: p.ink),
        bodySmall: WallText.caption.copyWith(color: p.inkSoft),
      );

  // 圆角两档：12（小件）/ 20（卡片与按钮）。
  const r12 = BorderRadius.all(Radius.circular(12));
  const r20 = BorderRadius.all(Radius.circular(20));

  return base.copyWith(
    colorScheme: scheme,
    textTheme: textTheme,
    scaffoldBackgroundColor: p.paper,
    appBarTheme: AppBarTheme(
      backgroundColor: p.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 20,
      foregroundColor: p.ink,
      systemOverlayStyle: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.paper,
      surfaceTintColor: Colors.transparent,
      indicatorColor: p.accentWash,
      height: 64,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(fontSize: 12, color: p.inkSoft),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: scheme.onPrimary,
        minimumSize: const Size.fromHeight(52),
        shape: const RoundedRectangleBorder(borderRadius: r20),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ).copyWith(
        // primary.deep：按下去时颜色变深一点，不用阴影。
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.pressed) ? p.accentDeep : p.accent,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.ink,
        side: BorderSide(color: p.line),
        minimumSize: const Size.fromHeight(52),
        shape: const RoundedRectangleBorder(borderRadius: r20),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: p.brick),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: r12, borderSide: BorderSide(color: p.line)),
      enabledBorder: OutlineInputBorder(borderRadius: r12, borderSide: BorderSide(color: p.line)),
      focusedBorder: OutlineInputBorder(
        borderRadius: r12,
        borderSide: BorderSide(color: p.accent, width: 1.6),
      ),
    ),
    dividerTheme: DividerThemeData(color: p.line, space: 1),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFFEFE6D8) : p.ink,
      contentTextStyle: TextStyle(color: dark ? p.paper : Colors.white),
    ),
    cupertinoOverrideTheme: CupertinoThemeData(
      brightness: brightness,
      primaryColor: p.accent,
      scaffoldBackgroundColor: p.paper,
      textTheme: CupertinoTextThemeData(
        primaryColor: p.ink,
        textStyle: WallText.body.copyWith(color: p.ink),
      ),
    ),
  );
}
