import 'package:material_ui/material_ui.dart';

/// Atlas panel design tokens, ported from
/// `resources/js/styles/atlas-system.css`. Keeping the palette identical to the
/// web panel is what makes the app read as the same product rather than a
/// wrapper — same graphite scale, same teal accent, same radii.
class AtlasColors {
  const AtlasColors._();

  // --atl-graphite-*
  static const Color graphite0 = Color(0xFF0B0D11); // --sys-bg
  static const Color graphite50 = Color(0xFF0F1217); // --sys-layer
  static const Color graphite100 = Color(0xFF13171D); // --sys-layer-raised
  static const Color graphite150 = Color(0xFF181D24);
  static const Color graphite200 = Color(0xFF1E242D);
  static const Color graphite300 = Color(0xFF2A313C);
  static const Color graphite500 = Color(0xFF5C6573); // --sys-text-disabled
  static const Color graphite600 = Color(0xFF858E9C); // --sys-text-tertiary
  static const Color graphite700 = Color(0xFFABB3BF); // --sys-text-secondary
  static const Color graphite800 = Color(0xFFD3D8E0);
  static const Color graphite900 = Color(0xFFECEFF4); // --sys-text

  // --atl-teal-* : the accent
  static const Color teal300 = Color(0xFF5EEAD4); // hover
  static const Color teal400 = Color(0xFF2DD4BF); // --sys-accent
  static const Color teal500 = Color(0xFF14B8A6); // pressed
  static const Color teal950 = Color(0xFF042F2E); // accent ink

  // status
  static const Color success = Color(0xFF4ADE80);
  static const Color warning = Color(0xFFFBBF24);
  static const Color danger = Color(0xFFF87171);
  static const Color info = Color(0xFF60A5FA);

  // --sys-stroke*
  static const Color strokeCard = Color(0x10ECEFF4); // 6.5%
  static const Color stroke = Color(0x16ECEFF4); // 8.5%
  static const Color strokeStrong = Color(0x24ECEFF4); // 14%
  static const Color fillHover = Color(0x0BECEFF4); // 4.5%
  static const Color fillSelected = Color(0x12ECEFF4); // 7%
}

/// Panel radii: --atl-radius-sm/md/lg/xl.
class AtlasRadius {
  const AtlasRadius._();

  static const double sm = 4;
  static const double md = 6;
  static const double lg = 8;
  static const double xl = 12;
}

/// Fluent-2 motion from the panel: short and decelerating.
class AtlasMotion {
  const AtlasMotion._();

  static const Duration fast = Duration(milliseconds: 120);
  static const Duration normal = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 320);

  static const Curve decelerate = Cubic(0.1, 0.9, 0.2, 1);
  static const Curve accelerate = Cubic(0.9, 0.1, 1, 0.2);
}

/// Dark-only theme, matching the panel which ships dark by default.
class AtlasTheme {
  const AtlasTheme._();

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: AtlasColors.teal400,
      onPrimary: AtlasColors.teal950,
      primaryContainer: AtlasColors.teal950,
      onPrimaryContainer: AtlasColors.teal300,
      secondary: AtlasColors.teal300,
      onSecondary: AtlasColors.teal950,
      tertiary: AtlasColors.info,
      surface: AtlasColors.graphite50,
      onSurface: AtlasColors.graphite900,
      surfaceContainerLowest: AtlasColors.graphite0,
      surfaceContainerLow: AtlasColors.graphite50,
      surfaceContainer: AtlasColors.graphite100,
      surfaceContainerHigh: AtlasColors.graphite150,
      surfaceContainerHighest: AtlasColors.graphite200,
      onSurfaceVariant: AtlasColors.graphite700,
      outline: AtlasColors.graphite300,
      outlineVariant: AtlasColors.graphite200,
      error: AtlasColors.danger,
      onError: Color(0xFF2B0B0B),
      errorContainer: Color(0xFF3A1414),
      onErrorContainer: Color(0xFFFFDAD6),
      inverseSurface: AtlasColors.graphite900,
      onInverseSurface: AtlasColors.graphite0,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: Brightness.dark,
    );

    return base.copyWith(
      scaffoldBackgroundColor: AtlasColors.graphite0,
      canvasColor: AtlasColors.graphite0,
      appBarTheme: AppBarTheme(
        backgroundColor: AtlasColors.graphite0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AtlasColors.graphite900,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: AtlasColors.graphite50,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AtlasRadius.xl),
          side: const BorderSide(color: AtlasColors.strokeCard),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AtlasColors.stroke,
        space: 1,
        thickness: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AtlasColors.graphite50,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AtlasColors.fillSelected,
        elevation: 0,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStatePropertyAll(
          base.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? AtlasColors.teal400 : AtlasColors.graphite600,
          );
        }),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AtlasColors.teal400,
        unselectedLabelColor: AtlasColors.graphite600,
        indicatorColor: AtlasColors.teal400,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelStyle: base.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: base.textTheme.labelLarge,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: AtlasColors.graphite600,
        textColor: AtlasColors.graphite900,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AtlasRadius.lg),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AtlasColors.graphite100,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AtlasRadius.lg),
          borderSide: const BorderSide(color: AtlasColors.stroke),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AtlasRadius.lg),
          borderSide: const BorderSide(color: AtlasColors.stroke),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AtlasRadius.lg),
          borderSide: const BorderSide(color: AtlasColors.teal400, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AtlasRadius.lg),
          borderSide: const BorderSide(color: AtlasColors.danger),
        ),
        labelStyle: const TextStyle(color: AtlasColors.graphite600),
        hintStyle: const TextStyle(color: AtlasColors.graphite500),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AtlasColors.teal400,
          foregroundColor: AtlasColors.teal950,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AtlasRadius.lg),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AtlasColors.graphite900,
          side: const BorderSide(color: AtlasColors.strokeStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AtlasRadius.lg),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AtlasColors.teal300),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: AtlasColors.graphite700),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: AtlasColors.graphite150,
        side: const BorderSide(color: AtlasColors.stroke),
        labelStyle: base.textTheme.labelSmall?.copyWith(
          color: AtlasColors.graphite800,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AtlasColors.teal400,
        linearTrackColor: AtlasColors.graphite200,
        circularTrackColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AtlasColors.graphite100,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AtlasRadius.xl),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AtlasColors.graphite100,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AtlasRadius.xl + 4),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AtlasColors.graphite300,
        contentTextStyle: const TextStyle(color: AtlasColors.graphite900),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AtlasRadius.lg),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AtlasColors.graphite300,
          borderRadius: BorderRadius.circular(AtlasRadius.sm),
        ),
        textStyle: const TextStyle(
          color: AtlasColors.graphite900,
          fontSize: 12,
        ),
      ),
      textTheme: _textTheme(base.textTheme),
    );
  }

  static TextTheme _textTheme(TextTheme base) => base
      .copyWith(
        headlineSmall: base.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        titleLarge: base.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        titleSmall: base.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
        bodyLarge: base.bodyLarge?.copyWith(height: 1.45),
        bodyMedium: base.bodyMedium?.copyWith(height: 1.45),
        labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        labelMedium: base.labelMedium?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
          color: AtlasColors.graphite600,
        ),
        labelSmall: base.labelSmall?.copyWith(letterSpacing: 0.3),
      )
      .apply(
        bodyColor: AtlasColors.graphite900,
        displayColor: AtlasColors.graphite900,
      );
}
