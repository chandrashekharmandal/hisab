import 'package:material_ui/material_ui.dart';

import 'aurora.dart';

abstract final class Insets {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

abstract final class Gaps {
  static const h4 = SizedBox(height: 4);
  static const h8 = SizedBox(height: 8);
  static const h12 = SizedBox(height: 12);
  static const h16 = SizedBox(height: 16);
  static const h20 = SizedBox(height: 20);
  static const h24 = SizedBox(height: 24);
  static const h32 = SizedBox(height: 32);
  static const w4 = SizedBox(width: 4);
  static const w8 = SizedBox(width: 8);
  static const w12 = SizedBox(width: 12);
  static const w16 = SizedBox(width: 16);
  static const w24 = SizedBox(width: 24);
}

/// App-specific colours on top of Material's scheme.
@immutable
class HisabColors extends ThemeExtension<HisabColors> {
  const HisabColors({
    required this.income,
    required this.expense,
    required this.warn,
    required this.cash,
    required this.funds,
    required this.stocks,
    required this.heroStart,
    required this.heroEnd,
    required this.border,
    required this.muted,
  });

  // Allocation colours: slots 1–3 of a colour-blind-validated categorical
  // palette (blue, orange, aqua), stepped separately for dark mode.
  static const light = HisabColors(
    income: Color(0xFF0E8A4F),
    expense: Color(0xFFD14343),
    warn: Color(0xFFE08A00),
    cash: Color(0xFF2A78D6),
    funds: Color(0xFFEB6834),
    stocks: Color(0xFF1BAF7A),
    heroStart: Color(0xFF3525C9),
    heroEnd: Color(0xFF8B3FE8),
    border: Color(0xFFE6E7EF),
    muted: Color(0xFF6B6F80),
  );

  static const dark = HisabColors(
    income: Color(0xFF4BD18B),
    expense: Color(0xFFFF8A80),
    warn: Color(0xFFFFB74D),
    cash: Color(0xFF3987E5),
    funds: Color(0xFFD95926),
    stocks: Color(0xFF199E70),
    heroStart: Color(0xFF2A1FA3),
    heroEnd: Color(0xFF6D2BC4),
    border: Color(0xFF262838),
    muted: Color(0xFF9DA1B4),
  );

  final Color income;
  final Color expense;
  final Color warn;
  final Color cash;
  final Color funds;
  final Color stocks;
  final Color heroStart;
  final Color heroEnd;
  final Color border;
  final Color muted;

  static HisabColors of(BuildContext context) =>
      Theme.of(context).extension<HisabColors>() ?? light;

  LinearGradient get hero => LinearGradient(
    colors: [heroStart, heroEnd],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  @override
  HisabColors copyWith() => this;

  @override
  HisabColors lerp(HisabColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return HisabColors(
      income: l(income, other.income),
      expense: l(expense, other.expense),
      warn: l(warn, other.warn),
      cash: l(cash, other.cash),
      funds: l(funds, other.funds),
      stocks: l(stocks, other.stocks),
      heroStart: l(heroStart, other.heroStart),
      heroEnd: l(heroEnd, other.heroEnd),
      border: l(border, other.border),
      muted: l(muted, other.muted),
    );
  }
}

abstract final class AppTheme {
  static const seed = Color(0xFF4F46E5);

  static ThemeData light() => _build(
    ColorScheme.fromSeed(
      seedColor: seed,
      surface: const Color(0xFFF5F6FA),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Colors.white,
    ),
    HisabColors.light,
  );

  static ThemeData dark() => _build(
    ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
      surface: const Color(0xFF0D0E14),
      surfaceContainerLowest: const Color(0xFF13141C),
      surfaceContainerLow: const Color(0xFF171923),
    ),
    HisabColors.dark,
  );

  static ThemeData _build(ColorScheme scheme, HisabColors colors) {
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    final text = base.textTheme.copyWith(
      displaySmall: base.textTheme.displaySmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -1,
      ),
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      titleSmall: base.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    );
    final dark = scheme.brightness == Brightness.dark;
    // Cards and fields are slightly see-through so the aurora glows behind them.
    final glass = scheme.surfaceContainerLow.withValues(alpha: dark ? 0.82 : 0.86);
    return base.copyWith(
      extensions: [colors],
      // Screens are transparent; [AuroraTransitions] paints the backdrop.
      scaffoldBackgroundColor: Colors.transparent,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: AuroraTransitions(PredictiveBackPageTransitionsBuilder()),
          TargetPlatform.iOS: AuroraTransitions(FadeForwardsPageTransitionsBuilder()),
          TargetPlatform.macOS: AuroraTransitions(FadeForwardsPageTransitionsBuilder()),
          TargetPlatform.linux: AuroraTransitions(FadeForwardsPageTransitionsBuilder()),
          TargetPlatform.windows: AuroraTransitions(FadeForwardsPageTransitionsBuilder()),
          TargetPlatform.fuchsia: AuroraTransitions(FadeForwardsPageTransitionsBuilder()),
        },
      ),
      textTheme: text,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: text.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: glass,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: colors.border.withValues(alpha: dark ? 0.9 : 0.8)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 6,
        highlightElevation: 2,
        extendedTextStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: glass,
          selectedBackgroundColor: scheme.primary,
          selectedForegroundColor: scheme.onPrimary,
          side: BorderSide(color: colors.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(
          text.labelMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: glass,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: text.titleSmall,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: colors.border),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
      dividerTheme: DividerThemeData(color: colors.border, space: 1),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}
