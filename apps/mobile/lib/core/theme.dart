import 'package:flutter/material.dart';

/// 设计令牌：全局只在这里改颜色、圆角、间距、动效时长。
class T {
  const T._();

  /// 默认主色（黛青）。设置页可在若干预设色之间切换。
  static const Color seed = Color(0xFF3E7C8C);

  static const List<Color> accentPresets = <Color>[
    Color(0xFF3E7C8C), // 黛青
    Color(0xFF5B6BB5), // 靛蓝
    Color(0xFF8A6A4B), // 沉香
    Color(0xFF4E7A5A), // 苍绿
    Color(0xFF9A5B62), // 绛紫
    Color(0xFF6B6F78), // 石灰
  ];

  // 间距：全部是 4 的倍数。
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;
  static const double s8 = 32;

  static const double radiusSm = 10;
  static const double radiusMd = 16;
  static const double radiusLg = 20;

  /// 动效：克制。页面 200ms，弹窗 180ms，按压 120ms。
  static const Duration pageMotion = Duration(milliseconds: 200);
  static const Duration sheetMotion = Duration(milliseconds: 180);
  static const Duration pressMotion = Duration(milliseconds: 120);

  static const double pageInset = 16;
  static const double bottomBarSpace = 88;
}

class AppTheme {
  const AppTheme._();

  static ThemeData light(Color seed) => _build(seed, Brightness.light);
  static ThemeData dark(Color seed) => _build(seed, Brightness.dark);

  static ThemeData _build(Color seed, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness);

    // 深色用几乎无蓝的墨色作底，浅色用略带灰的白，避免纯黑纯白刺眼。
    final surface = isDark ? const Color(0xFF0E1116) : const Color(0xFFF7F8FA);
    final card = isDark ? const Color(0xFF171B22) : Colors.white;
    final hairline = isDark ? const Color(0x14FFFFFF) : const Color(0x11000000);

    final textTheme = base.textTheme
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface)
        .copyWith(
          titleLarge: base.textTheme.titleLarge?.copyWith(fontSize: 20, height: 1.4, fontWeight: FontWeight.w600),
          titleMedium: base.textTheme.titleMedium?.copyWith(fontSize: 17, height: 1.45, fontWeight: FontWeight.w600),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 15, height: 1.45),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 15, height: 1.45),
          bodySmall: base.textTheme.bodySmall?.copyWith(fontSize: 13, height: 1.4),
          labelLarge: base.textTheme.labelLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
          labelSmall: base.textTheme.labelSmall?.copyWith(fontSize: 11, height: 1.3),
        );

    return base.copyWith(
      scaffoldBackgroundColor: surface,
      canvasColor: surface,
      textTheme: textTheme,
      dividerTheme: DividerThemeData(color: hairline, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardTheme(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(T.radiusMd),
          side: BorderSide(color: hairline),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        contentPadding: const EdgeInsets.symmetric(horizontal: T.s4, vertical: T.s1),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF1E232C) : const Color(0xFFF1F3F6),
        contentPadding: const EdgeInsets.symmetric(horizontal: T.s3, vertical: T.s3),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(T.radiusSm),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(T.radiusSm),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(T.radiusSm),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(T.radiusSm),
          borderSide: BorderSide(color: scheme.error, width: 1.2),
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant.withValues(alpha: 0.7)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.radiusSm)),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.radiusSm)),
          side: BorderSide(color: hairline),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: textTheme.labelLarge),
      ),
      chipTheme: base.chipTheme.copyWith(
        side: BorderSide(color: hairline),
        labelStyle: textTheme.bodySmall,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.radiusSm)),
        padding: const EdgeInsets.symmetric(horizontal: T.s2, vertical: T.s1),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(T.radiusLg)),
        ),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.radiusMd)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF2A3039) : const Color(0xFF23272E),
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.radiusSm)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primary.withValues(alpha: isDark ? 0.24 : 0.14),
        elevation: 0,
        height: 64,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
