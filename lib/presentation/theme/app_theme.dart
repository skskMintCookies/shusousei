// アプリケーション全体の外観を定めるプレゼンテーション層のテーマ。起動時に MaterialApp へ渡し、各画面が Theme 経由で利用します。


import 'package:flutter/material.dart';


/// 日本語フォント、暗色の配色、文字階層と Material 部品の共通スタイルをまとめます。
class AppTheme {
  /// アセットとして登録された可変フォントのファミリー名。
  static const String fontFamily = 'NotoSansJP';

  /// 種色から暗色の [ColorScheme] を作り、画面、入力、ボタンなどの既定値を設定した [ThemeData] を返します。
  ///
  /// ボタンでは操作状態に応じて背景・枠線・文字・アイコンの色を解決します。
  static ThemeData dark() {
    const seed = Color(0xFFB68B2D);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ).copyWith(
          surface: const Color(0xFF15110E),
          surfaceContainerHighest: const Color(0xFF1E1713),
        );

    const radius = 18.0;
    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: scheme.surface,
      visualDensity: VisualDensity.standard,
    );

    final baseTextTheme = base.textTheme.apply(fontFamily: fontFamily);

    final textTheme = baseTextTheme.copyWith(
      displayLarge:
          baseTextTheme.displayLarge?.copyWith(fontWeight: FontWeight.w800),
      displayMedium:
          baseTextTheme.displayMedium?.copyWith(fontWeight: FontWeight.w800),
      displaySmall:
          baseTextTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800),
      headlineLarge:
          baseTextTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w800),
      headlineMedium:
          baseTextTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
      headlineSmall:
          baseTextTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
      titleLarge: baseTextTheme.titleLarge
          ?.copyWith(fontWeight: FontWeight.w700, fontSize: 22),
      titleMedium: baseTextTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w700, fontSize: 16),
      titleSmall: baseTextTheme.titleSmall
          ?.copyWith(fontWeight: FontWeight.w700, fontSize: 14),
      bodyLarge: baseTextTheme.bodyLarge
          ?.copyWith(fontWeight: FontWeight.w700, fontSize: 16, height: 1.5),
      bodyMedium: baseTextTheme.bodyMedium
          ?.copyWith(fontWeight: FontWeight.w700, fontSize: 14, height: 1.5),
      bodySmall: baseTextTheme.bodySmall
          ?.copyWith(fontWeight: FontWeight.w600, fontSize: 12, height: 1.4),
      labelLarge: baseTextTheme.labelLarge
          ?.copyWith(fontWeight: FontWeight.w700, fontSize: 12),
      labelMedium: baseTextTheme.labelMedium
          ?.copyWith(fontWeight: FontWeight.w700, fontSize: 11),
      labelSmall: baseTextTheme.labelSmall
          ?.copyWith(fontWeight: FontWeight.w600, fontSize: 10),
    );



    // 塗りつぶしボタンは同じ下地に異なる濃さの主色を合成し、通常・ホバー／フォーカス・押下を区別します。
    final buttonBase = scheme.surfaceContainerHighest.withValues(alpha: 0.72);
    final buttonBg = Color.alphaBlend(scheme.primary.withValues(alpha: 0.18), buttonBase);
    final buttonBgHover = Color.alphaBlend(scheme.primary.withValues(alpha: 0.24), buttonBase);
    final buttonBgPressed = Color.alphaBlend(scheme.primary.withValues(alpha: 0.30), buttonBase);
    final buttonBgDisabled = scheme.surfaceContainerHighest.withValues(alpha: 0.42);

    final buttonBorder = BorderSide(
      color: Colors.white.withValues(alpha: 0.12),
      width: 1,
    );

    final buttonBorderHover = BorderSide(
      color: scheme.primary.withValues(alpha: 0.36),
      width: 1,
    );

    final buttonBorderPressed = BorderSide(
      color: scheme.primary.withValues(alpha: 0.52),
      width: 1,
    );
    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: base.appBarTheme.copyWith(
        centerTitle: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: textTheme.titleLarge
      ),

      cardTheme: base.cardTheme.copyWith(
        shape: rounded,
        elevation: 0,
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.72),
        margin: EdgeInsets.zero,
      ),

      dialogTheme: base.dialogTheme.copyWith(
        shape: rounded,
        backgroundColor: scheme.surfaceContainerHighest,
      ),

      bottomSheetTheme: base.bottomSheetTheme.copyWith(
        backgroundColor: scheme.surfaceContainerHighest,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),

      snackBarTheme: base.snackBarTheme.copyWith(
        behavior: SnackBarBehavior.floating,
        shape: rounded,
      ),

      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        filled: true,

        fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),

          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),

          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),

          borderSide: BorderSide(
            color: scheme.primary.withValues(alpha: 0.85),
            width: 1.4,
          ),
        ),

        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          shape: MaterialStateProperty.all(rounded),
          padding: MaterialStateProperty.all(
            const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          ),
          textStyle: MaterialStateProperty.all(textTheme.titleMedium),
          elevation: MaterialStateProperty.all(0),
          shadowColor: MaterialStateProperty.all(Colors.transparent),
          surfaceTintColor: MaterialStateProperty.all(Colors.transparent),
          side: MaterialStateProperty.resolveWith((states) {
            if (states.contains(MaterialState.disabled)) return buttonBorder;
            if (states.contains(MaterialState.pressed)) return buttonBorderPressed;
            if (states.contains(MaterialState.hovered) ||
                states.contains(MaterialState.focused)) {
              return buttonBorderHover;
            }
            return buttonBorder;
          }),
          backgroundColor: MaterialStateProperty.resolveWith((states) {
            if (states.contains(MaterialState.disabled)) return buttonBgDisabled;
            if (states.contains(MaterialState.pressed)) return buttonBgPressed;
            if (states.contains(MaterialState.hovered) ||
                states.contains(MaterialState.focused)) {
              return buttonBgHover;
            }
            return buttonBg;
          }),
          foregroundColor: MaterialStateProperty.resolveWith((states) {
            final c = scheme.onSurface;
            if (states.contains(MaterialState.disabled)) {
              return c.withValues(alpha: 0.38);
            }
            return c;
          }),
          iconColor: MaterialStateProperty.resolveWith((states) {
            final c = scheme.onSurface;
            if (states.contains(MaterialState.disabled)) {
              return c.withValues(alpha: 0.38);
            }
            return c;
          }),
          overlayColor: MaterialStateProperty.resolveWith((states) {
            if (states.contains(MaterialState.pressed)) {
              return scheme.primary.withValues(alpha: 0.10);
            }
            if (states.contains(MaterialState.hovered) ||
                states.contains(MaterialState.focused)) {
              return scheme.primary.withValues(alpha: 0.07);
            }
            return null;
          }),
        ),
      ),


      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          shape: MaterialStateProperty.all(rounded),
          padding: MaterialStateProperty.all(
            const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          ),
          textStyle: MaterialStateProperty.all(textTheme.titleMedium),
          elevation: MaterialStateProperty.all(0),
          shadowColor: MaterialStateProperty.all(Colors.transparent),
          surfaceTintColor: MaterialStateProperty.all(Colors.transparent),
          side: MaterialStateProperty.resolveWith((states) {
            if (states.contains(MaterialState.disabled)) {
              return BorderSide(color: Colors.white.withValues(alpha: 0.10));
            }
            if (states.contains(MaterialState.pressed)) return buttonBorderPressed;
            if (states.contains(MaterialState.hovered) ||
                states.contains(MaterialState.focused)) {
              return buttonBorderHover;
            }
            return BorderSide(color: Colors.white.withValues(alpha: 0.16));
          }),
          backgroundColor: MaterialStateProperty.resolveWith((states) {
            if (states.contains(MaterialState.pressed)) {
              return scheme.surfaceContainerHighest.withValues(alpha: 0.36);
            }
            if (states.contains(MaterialState.hovered) ||
                states.contains(MaterialState.focused)) {
              return scheme.surfaceContainerHighest.withValues(alpha: 0.30);
            }
            return Colors.transparent;
          }),
          foregroundColor: MaterialStateProperty.resolveWith((states) {
            final c = scheme.onSurface;
            if (states.contains(MaterialState.disabled)) {
              return c.withValues(alpha: 0.38);
            }
            return c;
          }),
          iconColor: MaterialStateProperty.resolveWith((states) {
            final c = scheme.onSurface;
            if (states.contains(MaterialState.disabled)) {
              return c.withValues(alpha: 0.38);
            }
            return c;
          }),
          overlayColor: MaterialStateProperty.resolveWith((states) {
            if (states.contains(MaterialState.pressed)) {
              return scheme.primary.withValues(alpha: 0.08);
            }
            if (states.contains(MaterialState.hovered) ||
                states.contains(MaterialState.focused)) {
              return scheme.primary.withValues(alpha: 0.06);
            }
            return null;
          }),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          shape: MaterialStateProperty.all(rounded),
          padding: MaterialStateProperty.all(
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          textStyle: MaterialStateProperty.all(textTheme.titleSmall),
          foregroundColor: MaterialStateProperty.resolveWith((states) {
            final c = scheme.onSurface;
            if (states.contains(MaterialState.disabled)) {
              return c.withValues(alpha: 0.38);
            }
            return c.withValues(alpha: 0.90);
          }),
          iconColor: MaterialStateProperty.resolveWith((states) {
            final c = scheme.onSurface;
            if (states.contains(MaterialState.disabled)) {
              return c.withValues(alpha: 0.38);
            }
            return c.withValues(alpha: 0.90);
          }),
          overlayColor: MaterialStateProperty.resolveWith((states) {
            if (states.contains(MaterialState.pressed)) {
              return scheme.primary.withValues(alpha: 0.10);
            }
            if (states.contains(MaterialState.hovered) ||
                states.contains(MaterialState.focused)) {
              return scheme.primary.withValues(alpha: 0.07);
            }
            return null;
          }),
        ),
      ),

dividerTheme: base.dividerTheme.copyWith(
        color: Colors.white.withValues(alpha: 0.10),
        thickness: 1,
        space: 1,
      ),
    );
  }
}
