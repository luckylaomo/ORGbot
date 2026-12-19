/// ORG bot 的设计令牌与主题。
///
/// 与旧版（长生渡 Studio）的区别：
/// - 主色改为更中性的靛蓝，避免和某个具体插件绑死；
/// - 增加「状态色」语义（在线/离线/异常），机器人列表要一眼看出状态；
/// - 圆角与间距统一，卡片更扁平，靠描边而不是阴影分层。
library;

import 'package:flutter/material.dart';

class D {
  const D._();

  /// 默认主色。
  static const Color seed = Color(0xFF4C6FE7);

  static const List<Color> accentPresets = <Color>[
    Color(0xFF4C6FE7), // 靛蓝
    Color(0xFF3E7C8C), // 黛青
    Color(0xFF5B6BB5), // 紫罗兰
    Color(0xFF4E7A5A), // 苍绿
    Color(0xFF9A5B62), // 绛红
    Color(0xFF6B6F78), // 石灰
  ];

  // 状态色：在线 / 启动中 / 离线 / 异常
  static const Color online = Color(0xFF3F9F6F);
  static const Color starting = Color(0xFFC79A3E);
  static const Color offline = Color(0xFF8A8F98);
  static const Color error = Color(0xFFD2564B);

  // 间距
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;
  static const double s8 = 32;

  // 圆角
  static const double radiusSm = 10;
  static const double radiusMd = 16;
  static const double radiusLg = 22;

  // 动效
  static const Duration fast = Duration(milliseconds: 120);
  static const Duration normal = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 320);

  static const double pageInset = 16;
  static const double bottomSpace = 96;

  /// 列表错峰入场的单项延迟。
  static const Duration stagger = Duration(milliseconds: 34);
}

class AppTheme {
  const AppTheme._();

  static ThemeData light(Color seed) => _build(seed, Brightness.light);
  static ThemeData dark(Color seed) => _build(seed, Brightness.dark);

  static ThemeData _build(Color seed, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness);

    final surface = isDark ? const Color(0xFF0D1015) : const Color(0xFFF6F7F9);
    final card = isDark ? const Color(0xFF161A21) : Colors.white;
    final hairline = isDark ? const Color(0x1FFFFFFF) : const Color(0x14000000);

    final text = base.textTheme
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface)
        .copyWith(
          headlineSmall: base.textTheme.headlineSmall?.copyWith(fontSize: 24, fontWeight: FontWeight.w700, height: 1.3),
          titleLarge: base.textTheme.titleLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w600, height: 1.35),
          titleMedium: base.textTheme.titleMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.w600, height: 1.4),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 15, height: 1.5),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 14, height: 1.5),
          bodySmall: base.textTheme.bodySmall?.copyWith(fontSize: 12.5, height: 1.45),
          labelLarge: base.textTheme.labelLarge?.copyWith(fontSize: 14.5, fontWeight: FontWeight.w600),
          labelSmall: base.textTheme.labelSmall?.copyWith(fontSize: 11, height: 1.3),
        );

    return base.copyWith(
      scaffoldBackgroundColor: surface,
      canvasColor: surface,
      textTheme: text,
      dividerTheme: DividerThemeData(color: hairline, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardTheme(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(D.radiusMd),
          side: BorderSide(color: hairline),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        contentPadding: const EdgeInsets.symmetric(horizontal: D.s4, vertical: D.s1),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF1D222B) : const Color(0xFFEFF1F5),
        contentPadding: const EdgeInsets.symmetric(horizontal: D.s3, vertical: D.s3),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(D.radiusSm),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(D.radiusSm),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(D.radiusSm),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(D.radiusSm),
          borderSide: BorderSide(color: scheme.error, width: 1.2),
        ),
        hintStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant.withValues(alpha: 0.65)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(D.radiusSm)),
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(D.radiusSm)),
          side: BorderSide(color: hairline),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(textStyle: text.labelLarge)),
      chipTheme: base.chipTheme.copyWith(
        side: BorderSide(color: hairline),
        labelStyle: text.bodySmall,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(D.radiusSm)),
        padding: const EdgeInsets.symmetric(horizontal: D.s2, vertical: D.s1),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(D.radiusLg)),
        ),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(D.radiusMd)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF2A303A) : const Color(0xFF23272E),
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(D.radiusSm)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primary.withValues(alpha: isDark ? 0.26 : 0.14),
        elevation: 0,
        height: 66,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return text.labelSmall?.copyWith(
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(size: 23, color: selected ? scheme.primary : scheme.onSurfaceVariant);
        }),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearMinHeight: 6,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(D.radiusMd)),
      ),
    );
  }
}
