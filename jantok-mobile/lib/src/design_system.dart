import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

export 'jantok_icons.dart';
export 'interactive.dart';
export 'layout.dart';
import 'jantok_icons.dart';
import 'layout.dart';

abstract final class JantokColors {
  static const progressGreen = Color(0xFF78C94A);
  static const softShadow = Color(0x070F3D2E);
  static const lightShadow = Color(0x050F3D2E);
  static const translucentSage = Color(0x665FA383);
  static const paleInk = Color(0xDDE3F1EA);
  static const border = Color(0xFFD5E0DA);
  static const forest = Color(0xFF0F3D2E);
  static const forestDeep = Color(0xFF082A1E);
  static const forestSoft = Color(0xFF1F6B4F);
  static const sage = Color(0xFF5FA383);
  static const sageLight = Color(0xFFE3F1EA);
  static const gold = Color(0xFF876020);
  static const goldLight = Color(0xFFFFF0CD);
  static const ivory = Color(0xFFFAF8F4);
  static const peach = Color(0xFFFFE5D5);
  static const sky = Color(0xFFE5EFFB);
  static const lavender = Color(0xFFEEE7FB);
  static const cream = Color(0xFFFFFFFF);
  static const ink = Color(0xFF0B1F17);
  static const muted = Color(0xFF52645A);
  static const danger = Color(0xFF7A3B2E);
}

abstract final class JantokSpace {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const xxl = 48.0;
}

abstract final class JantokRadius {
  static const field = 16.0;
  static const card = 24.0;
  static const hero = 24.0;
  static const pill = 999.0;
}

abstract final class JantokType {
  static const screen = TextStyle(
    fontFamily: 'Onest',
    fontSize: 24,
    fontWeight: FontWeight.w800,
    height: 1.25,
  );
  static const section = TextStyle(
    fontFamily: 'Onest',
    fontSize: 20,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );
  static const card = TextStyle(
    fontFamily: 'Onest',
    fontSize: 18,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );
  static const action = TextStyle(
    fontFamily: 'Onest',
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );
  static const body = TextStyle(
    fontFamily: 'Onest',
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.45,
  );
  static const caption = TextStyle(
    fontFamily: 'Onest',
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.4,
  );
  static const overline = TextStyle(
    fontFamily: 'Onest',
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: .66,
    height: 1.4,
  );
}

abstract final class JantokTheme {
  static WidgetStateProperty<Color?> overlay([
    Color color = JantokColors.forest,
  ]) => WidgetStateProperty.resolveWith((states) {
    if (states.contains(WidgetState.disabled)) return Colors.transparent;
    if (states.contains(WidgetState.focused)) {
      return color.withValues(alpha: .20);
    }
    if (states.contains(WidgetState.pressed)) {
      return color.withValues(alpha: .14);
    }
    if (states.contains(WidgetState.hovered)) {
      return color.withValues(alpha: .08);
    }
    return null;
  });

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: JantokColors.forest,
      onPrimary: Colors.white,
      primaryContainer: JantokColors.sageLight,
      onPrimaryContainer: JantokColors.forestDeep,
      secondary: JantokColors.forestSoft,
      onSecondary: Colors.white,
      secondaryContainer: JantokColors.goldLight,
      onSecondaryContainer: JantokColors.forestDeep,
      tertiary: JantokColors.forestSoft,
      surface: JantokColors.ivory,
      onSurface: JantokColors.ink,
      error: JantokColors.danger,
      errorContainer: Color(0xFFF3E3DF),
      onErrorContainer: JantokColors.danger,
      outline: Color(0xFF75877D),
      outlineVariant: Color(0xFFD5E0DA),
    );
    const text = TextTheme(
      displayLarge: JantokType.screen,
      displayMedium: JantokType.screen,
      displaySmall: JantokType.screen,
      headlineLarge: JantokType.screen,
      headlineMedium: JantokType.screen,
      headlineSmall: JantokType.screen,
      titleLarge: JantokType.section,
      titleMedium: JantokType.card,
      titleSmall: JantokType.action,
      bodyLarge: TextStyle(
        fontFamily: 'Onest',
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.45,
      ),
      bodyMedium: JantokType.body,
      bodySmall: JantokType.caption,
      labelLarge: JantokType.action,
      labelMedium: JantokType.caption,
      labelSmall: JantokType.overline,
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    final buttons = ButtonStyle(
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.disabled) ? JantokColors.muted : null,
      ),
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? JantokColors.sageLight
            : null,
      ),
      minimumSize: const WidgetStatePropertyAll(Size(44, 48)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      textStyle: const WidgetStatePropertyAll(JantokType.action),
      shape: WidgetStatePropertyAll(shape),
      animationDuration: const Duration(milliseconds: 180),
      overlayColor: overlay(),
      side: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? const BorderSide(color: JantokColors.gold, width: 2)
            : const BorderSide(color: Colors.transparent, width: 2),
      ),
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Onest',
      fontFamilyFallback: const [],
      colorScheme: scheme,
      // Every page is painted on JantokBackdrop by the page transition, so the
      // scaffolds and app bars themselves stay transparent.
      scaffoldBackgroundColor: Colors.transparent,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: JantokPageTransitionsBuilder(),
          TargetPlatform.iOS: JantokPageTransitionsBuilder(),
          TargetPlatform.macOS: JantokPageTransitionsBuilder(),
          TargetPlatform.windows: JantokPageTransitionsBuilder(),
          TargetPlatform.linux: JantokPageTransitionsBuilder(),
          TargetPlatform.fuchsia: JantokPageTransitionsBuilder(),
        },
      ),
      textTheme: text.apply(
        bodyColor: JantokColors.ink,
        displayColor: JantokColors.forestDeep,
      ),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      hoverColor: JantokColors.forest.withValues(alpha: .08),
      focusColor: JantokColors.forest.withValues(alpha: .20),
      highlightColor: JantokColors.forest.withValues(alpha: .14),
      splashFactory: InkRipple.splashFactory,
      iconTheme: const IconThemeData(size: 24, color: JantokColors.forest),
      appBarTheme: const AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: JantokColors.forestDeep,
        titleTextStyle: JantokType.screen,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: JantokColors.cream,
        labelStyle: JantokType.body.copyWith(color: JantokColors.muted),
        hintStyle: JantokType.body.copyWith(color: JantokColors.muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF75877D)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: JantokColors.forest, width: 2),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 8),
        color: JantokColors.cream,
        surfaceTintColor: Colors.transparent,
        // Ink from a tile inside a card must follow the card's corners.
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: JantokColors.cream,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        menuPadding: EdgeInsets.zero,
        labelTextStyle: WidgetStatePropertyAll(
          JantokType.body.copyWith(color: JantokColors.ink),
        ),
        shape: shape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: JantokColors.cream,
        surfaceTintColor: Colors.transparent,
        constraints: const BoxConstraints(minWidth: 280, maxWidth: 520),
        titleTextStyle: JantokType.section.copyWith(color: JantokColors.ink),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: JantokColors.ivory,
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        constraints: BoxConstraints(maxWidth: 640),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: JantokColors.forestDeep,
        contentTextStyle: JantokType.body.copyWith(color: Colors.white),
        shape: shape,
      ),
      expansionTileTheme: ExpansionTileThemeData(
        shape: shape,
        collapsedShape: shape,
        clipBehavior: Clip.antiAlias,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: JantokColors.forest,
        foregroundColor: Colors.white,
        extendedTextStyle: JantokType.action,
        shape: shape,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: buttons.copyWith(overlayColor: overlay(Colors.white)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: buttons.copyWith(
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.disabled)
                  ? JantokColors.muted.withValues(alpha: .35)
                  : JantokColors.forest,
              width: states.contains(WidgetState.focused) ? 2 : 1,
            ),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: buttons),
      iconButtonTheme: IconButtonThemeData(
        style: buttons.copyWith(
          padding: const WidgetStatePropertyAll(EdgeInsets.all(12)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: JantokColors.cream,
        selectedColor: JantokColors.sageLight,
        side: const BorderSide(color: Color(0xFF75877D)),
        labelStyle: JantokType.action.copyWith(
          fontSize: 14,
          color: JantokColors.ink,
        ),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        shape: const StadiumBorder(),
      ),
      datePickerTheme: const DatePickerThemeData(
        yearShape: WidgetStatePropertyAll(StadiumBorder()),
      ),
      listTileTheme: ListTileThemeData(
        shape: shape,
        minTileHeight: 56,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        titleTextStyle: JantokType.action,
        subtitleTextStyle: JantokType.caption,
      ),
      dividerTheme: const DividerThemeData(color: Color(0xFFD5E0DA)),
    );
  }
}

class JantokWordmark extends StatelessWidget {
  const JantokWordmark({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'JANTOK',
    header: true,
    child: compact
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const JantokLogoMark(size: 36),
              const SizedBox(width: JantokSpace.xs),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'JANTOK',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      letterSpacing: 2.2,
                      color: JantokColors.forestDeep,
                    ),
                  ),
                ),
              ),
            ],
          )
        : Image.asset(
            'assets/brand/jantok-logo-full.png',
            height: 154,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
  );
}

class JantokLogoMark extends StatelessWidget {
  const JantokLogoMark({super.key, this.size = 48});
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/brand/jantok-mark.png',
    width: size,
    height: size,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.high,
  );
}

class JantokSurface extends StatelessWidget {
  const JantokSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(JantokSpace.md),
    this.color,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? JantokColors.cream,
      borderRadius: BorderRadius.circular(JantokRadius.card),
      boxShadow: const [
        BoxShadow(
          color: Color(0x140F3D2E),
          blurRadius: 32,
          offset: Offset(0, 12),
        ),
      ],
    ),
    child: child,
  );
}

class JantokSectionHeader extends StatelessWidget {
  const JantokSectionHeader({super.key, required this.title, this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: JantokSpace.sm, bottom: JantokSpace.xs),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        ?action,
      ],
    ),
  );
}

class JantokIconBadge extends StatelessWidget {
  const JantokIconBadge(this.icon, {super.key, this.gold = false});
  final IconData icon;
  final bool gold;

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      color: gold ? JantokColors.forest : JantokColors.sageLight,
      borderRadius: BorderRadius.circular(24),
    ),
    child: JantokIcon(icon, color: gold ? Colors.white : JantokColors.forest),
  );
}

class AsyncStateView extends StatelessWidget {
  const AsyncStateView({
    super.key,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.child,
  });
  final bool loading;
  final Object? error;
  final VoidCallback onRetry;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (error != null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(JantokSpace.lg),
            child: JantokSurface(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const JantokIconBadge(Icons.cloud_off_rounded),
                  const SizedBox(height: JantokSpace.md),
                  Text(
                    switch (Localizations.localeOf(context).languageCode) {
                      'kk' =>
                        'Деректер жүктелмеді. Байланысты тексеріп, қайталаңыз.',
                      'en' => 'Could not load your information. Check your connection and retry.',
                      _ => 'Не удалось загрузить данные. Проверьте соединение и повторите.',
                    },
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: JantokSpace.md),
                  FilledButton.tonalIcon(
                    onPressed: onRetry,
                    icon: const JantokIcon(Icons.refresh),
                    label: Text(switch (Localizations.localeOf(context)
                        .languageCode) {
                      'kk' => 'Қайталау',
                      'en' => 'Retry',
                      _ => 'Повторить',
                    }),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return child;
  }
}

class FoodPhotoFallback extends StatelessWidget {
  const FoodPhotoFallback({super.key, this.height = 180});
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'Meal image unavailable',
    child: Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [JantokColors.sageLight, Color(0xFFD5E9DE)],
        ),
        borderRadius: BorderRadius.circular(JantokRadius.card),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          JantokIcon(
            Icons.eco_rounded,
            size: height * .58,
            color: Colors.white.withValues(alpha: .46),
          ),
          Container(
            width: 70,
            height: 70,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: JantokColors.cream,
            ),
            child: const JantokIcon(
              Icons.restaurant,
              size: 34,
              color: JantokColors.forest,
            ),
          ),
        ],
      ),
    ),
  );
}

String formatKzt(dynamic amount) {
  final value = amount is num ? amount : num.tryParse('$amount') ?? 0;
  return '${NumberFormat('#,##0', 'ru').format(value)} ₸';
}
