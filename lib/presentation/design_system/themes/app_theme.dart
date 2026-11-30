import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../tokens/design_tokens.dart';

class AppTheme {
  final ThemeData lightTheme;
  final ThemeData darkTheme;
  final ThemeMode themeMode;
  final Locale locale;
  final double textScaleFactor;

  const AppTheme({
    required this.lightTheme,
    required this.darkTheme,
    this.themeMode = ThemeMode.system,
    this.locale = const Locale('en', 'US'),
    this.textScaleFactor = 1.0,
  });

  AppTheme copyWith({
    ThemeData? lightTheme,
    ThemeData? darkTheme,
    ThemeMode? themeMode,
    Locale? locale,
    double? textScaleFactor,
  }) {
    return AppTheme(
      lightTheme: lightTheme ?? this.lightTheme,
      darkTheme: darkTheme ?? this.darkTheme,
      themeMode: themeMode ?? this.themeMode,
      locale: locale ?? this.locale,
      textScaleFactor: textScaleFactor ?? this.textScaleFactor,
    );
  }

  static const AppTheme defaultTheme = AppTheme(
    lightTheme: _lightTheme,
    darkTheme: _darkTheme,
  );

  // ===========================================================================
  // LIGHT THEME
  // ===========================================================================

  static final ThemeData _lightTheme = _buildLightTheme();

  static ThemeData _buildLightTheme() {
    final colorScheme = ColorScheme.light(
      primary: DesignTokens.primary500,
      onPrimary: Colors.white,
      primaryContainer: DesignTokens.primary100,
      onPrimaryContainer: DesignTokens.primary900,
      secondary: DesignTokens.secondary500,
      onSecondary: Colors.white,
      secondaryContainer: DesignTokens.secondary100,
      onSecondaryContainer: DesignTokens.secondary900,
      tertiary: DesignTokens.info,
      onTertiary: Colors.white,
      tertiaryContainer: DesignTokens.infoLight,
      onTertiaryContainer: DesignTokens.infoDark,
      error: DesignTokens.error,
      onError: Colors.white,
      errorContainer: DesignTokens.errorLight,
      onErrorContainer: DesignTokens.errorDark,
      surface: Colors.white,
      onSurface: DesignTokens.neutral900,
      surfaceContainerHighest: DesignTokens.neutral100,
      onSurfaceVariant: DesignTokens.neutral600,
      outline: DesignTokens.neutral300,
      outlineVariant: DesignTokens.neutral200,
      shadow: DesignTokens.neutral900.withValues(alpha: 0.1),
      scrim: DesignTokens.neutral900.withValues(alpha: 0.3),
      inverseSurface: DesignTokens.neutral900,
      onInverseSurface: DesignTokens.neutral50,
      inversePrimary: DesignTokens.primary400,
    );

    final textTheme = _buildTextTheme(colorScheme);

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      textTheme: textTheme,
      fontFamily: DesignTokens.fontFamilyPrimary,
      scaffoldBackgroundColor: colorScheme.surface,
      canvasColor: colorScheme.surface,
      brightness: Brightness.light,

      // App Bar
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: true,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: colorScheme.primary,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: DesignTokens.weightSemiBold,
          color: colorScheme.onSurface,
        ),
        iconTheme: IconThemeData(
          color: colorScheme.onSurface,
          size: 24,
        ),
        actionsIconTheme: IconThemeData(
          color: colorScheme.onSurface,
          size: 24,
        ),
      ),

      // Bottom Navigation
      navigationBarTheme: NavigationBarThemeData(
        height: DesignTokens.bottomNavHeight,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: colorScheme.surface,
        indicatorColor: colorScheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            fontWeight: isSelected ? DesignTokens.weightSemiBold : DesignTokens.weightMedium,
            color: isSelected ? colorScheme.primary : colorScheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: isSelected ? colorScheme.primary : colorScheme.onSurfaceVariant,
            size: DesignTokens.bottomNavItemSize,
          );
        }),
      ),

      // Buttons
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          shadowColor: Colors.transparent,
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          disabledBackgroundColor: colorScheme.primaryContainer,
          disabledForegroundColor: colorScheme.onPrimaryContainer,
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.space4,
            vertical: DesignTokens.space3,
          ),
          minimumSize: const Size(DesignTokens.buttonMinWidth, DesignTokens.buttonHeightMd),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: DesignTokens.weightSemiBold,
          ),
        ).copyWith(
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.pressed)) {
              return colorScheme.onPrimary.withValues(alpha: 0.1);
            }
            if (states.contains(WidgetState.hovered)) {
              return colorScheme.onPrimary.withValues(alpha: 0.08);
            }
            return null;
          }),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.space4,
            vertical: DesignTokens.space3,
          ),
          minimumSize: const Size(DesignTokens.buttonMinWidth, DesignTokens.buttonHeightMd),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: DesignTokens.weightSemiBold,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.primary,
          side: BorderSide(color: colorScheme.primary, width: 1.5),
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.space4,
            vertical: DesignTokens.space3,
          ),
          minimumSize: const Size(DesignTokens.buttonMinWidth, DesignTokens.buttonHeightMd),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: DesignTokens.weightSemiBold,
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.primary,
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.space3,
            vertical: DesignTokens.space2,
          ),
          minimumSize: const Size(DesignTokens.buttonMinWidth, DesignTokens.buttonHeightSm),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: DesignTokens.weightSemiBold,
          ),
        ),
      ),

      // Input Fields
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space4,
          vertical: DesignTokens.space3,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          borderSide: BorderSide(color: colorScheme.outline, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          borderSide: BorderSide(color: colorScheme.outline, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          borderSide: BorderSide(color: colorScheme.error, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          borderSide: BorderSide(color: colorScheme.error, width: 2),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          borderSide: BorderSide(color: colorScheme.outlineVariant, width: 1),
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
        ),
        errorStyle: textTheme.bodySmall?.copyWith(
          color: colorScheme.error,
        ),
        floatingLabelStyle: textTheme.bodySmall?.copyWith(
          color: colorScheme.primary,
          fontWeight: DesignTokens.weightMedium,
        ),
        prefixIconColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return colorScheme.primary;
          }
          return colorScheme.onSurfaceVariant;
        }),
        suffixIconColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return colorScheme.primary;
          }
          return colorScheme.onSurfaceVariant;
        }),
      ),

      // Cards
      cardTheme: CardThemeData(
        elevation: DesignTokens.cardElevation,
        shadowColor: colorScheme.shadow,
        surfaceTintColor: colorScheme.surfaceTint,
        color: colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
          side: BorderSide(color: colorScheme.outlineVariant, width: 1),
        ),
        margin: const EdgeInsets.all(DesignTokens.space2),
      ),

      // Dialogs
      dialogTheme: DialogThemeData(
        elevation: 8,
        shadowColor: colorScheme.shadow,
        surfaceTintColor: colorScheme.surfaceTint,
        backgroundColor: colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusXl),
        ),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: DesignTokens.weightSemiBold,
          color: colorScheme.onSurface,
        ),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),

      // Bottom Sheets
      bottomSheetTheme: BottomSheetThemeData(
        elevation: 8,
        shadowColor: colorScheme.shadow,
        surfaceTintColor: colorScheme.surfaceTint,
        backgroundColor: colorScheme.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(DesignTokens.radiusXl),
          ),
        ),
        modalBackgroundColor: colorScheme.surface,
        dragHandleColor: colorScheme.outlineVariant,
        showDragHandle: true,
      ),

      // Chips
      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.surfaceContainerHighest,
        selectedColor: colorScheme.primaryContainer,
        disabledColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        labelStyle: textTheme.labelMedium?.copyWith(
          color: colorScheme.onSurface,
        ),
        secondaryLabelStyle: textTheme.labelMedium?.copyWith(
          color: colorScheme.onPrimaryContainer,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space3,
          vertical: DesignTokens.space1,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
          side: BorderSide(color: colorScheme.outlineVariant, width: 1),
        ),
        side: BorderSide(color: colorScheme.outlineVariant, width: 1),
        brightness: Brightness.light,
      ),

      // Dividers
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: DesignTokens.dividerThickness,
        space: DesignTokens.space4,
      ),

      // List Tiles
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space4,
          vertical: DesignTokens.space1,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        ),
        tileColor: Colors.transparent,
        selectedTileColor: colorScheme.primaryContainer,
        iconColor: colorScheme.onSurfaceVariant,
        textColor: colorScheme.onSurface,
        titleTextStyle: textTheme.titleMedium?.copyWith(
          fontWeight: DesignTokens.weightMedium,
        ),
        subtitleTextStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        leadingAndTrailingTextStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),

      // Tooltips
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: colorScheme.inverseSurface,
          borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        ),
        textStyle: textTheme.bodySmall?.copyWith(
          color: colorScheme.onInverseSurface,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space3,
          vertical: DesignTokens.space2,
        ),
        verticalOffset: 8,
        preferBelow: true,
      ),

      // Snack Bars
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colorScheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onInverseSurface,
        ),
        actionTextColor: colorScheme.primary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        ),
        elevation: 4,
      ),

      // Floating Action Button
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 4,
        focusElevation: 6,
        hoverElevation: 8,
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
        ),
      ),

      // Sliders
      sliderTheme: SliderThemeData(
        activeTrackColor: colorScheme.primary,
        inactiveTrackColor: colorScheme.primaryContainer,
        thumbColor: colorScheme.primary,
        overlayColor: colorScheme.primary.withValues(alpha: 0.2),
        valueIndicatorColor: colorScheme.primary,
        valueIndicatorTextStyle: textTheme.labelSmall?.copyWith(
          color: colorScheme.onPrimary,
        ),
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
      ),

      // Tabs
      tabBarTheme: TabBarThemeData(
        labelColor: colorScheme.primary,
        unselectedLabelColor: colorScheme.onSurfaceVariant,
        indicatorColor: colorScheme.primary,
        indicatorSize: TabBarIndicatorSize.label,
        labelStyle: textTheme.labelLarge?.copyWith(
          fontWeight: DesignTokens.weightSemiBold,
        ),
        unselectedLabelStyle: textTheme.labelLarge?.copyWith(
          fontWeight: DesignTokens.weightMedium,
        ),
        dividerColor: colorScheme.outlineVariant,
      ),

      // Progress Indicators
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.primary,
        linearTrackColor: colorScheme.primaryContainer,
        circularTrackColor: colorScheme.primaryContainer,
      ),

      // Switch
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return colorScheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primaryContainer;
          }
          return colorScheme.surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return colorScheme.outline;
        }),
      ),

      // Checkbox
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(colorScheme.onPrimary),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return BorderSide(color: colorScheme.primary, width: 2);
          }
          return BorderSide(color: colorScheme.outline, width: 2);
        }),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        ),
      ),

      // Radio
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return colorScheme.onSurfaceVariant;
        }),
      ),

      // Expansion Tile
      expansionTileTheme: ExpansionTileThemeData(
        backgroundColor: colorScheme.surface,
        collapsedBackgroundColor: colorScheme.surface,
        textColor: colorScheme.onSurface,
        collapsedTextColor: colorScheme.onSurface,
        iconColor: colorScheme.onSurfaceVariant,
        collapsedIconColor: colorScheme.onSurfaceVariant,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),

      // Page Transitions
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
        },
      ),

      // Platform Overrides
      platform: TargetPlatform.android,
    );
  }

  // ===========================================================================
  // DARK THEME
  // ===========================================================================

  static final ThemeData _darkTheme = _buildDarkTheme();

  static ThemeData _buildDarkTheme() {
    final colorScheme = ColorScheme.dark(
      primary: DesignTokens.primary400,
      onPrimary: DesignTokens.primary950,
      primaryContainer: DesignTokens.primary800,
      onPrimaryContainer: DesignTokens.primary100,
      secondary: DesignTokens.secondary400,
      onSecondary: DesignTokens.secondary950,
      secondaryContainer: DesignTokens.secondary800,
      onSecondaryContainer: DesignTokens.secondary100,
      tertiary: DesignTokens.info,
      onTertiary: Colors.white,
      tertiaryContainer: DesignTokens.infoDark,
      onTertiaryContainer: DesignTokens.infoLight,
      error: DesignTokens.error,
      onError: Colors.white,
      errorContainer: DesignTokens.errorDark,
      onErrorContainer: DesignTokens.errorLight,
      surface: DesignTokens.neutral900,
      onSurface: DesignTokens.neutral50,
      surfaceContainerHighest: DesignTokens.neutral800,
      onSurfaceVariant: DesignTokens.neutral400,
      outline: DesignTokens.neutral700,
      outlineVariant: DesignTokens.neutral800,
      shadow: Colors.black.withValues(alpha: 0.3),
      scrim: Colors.black.withValues(alpha: 0.5),
      inverseSurface: DesignTokens.neutral50,
      onInverseSurface: DesignTokens.neutral900,
      inversePrimary: DesignTokens.primary600,
    );

    final textTheme = _buildTextTheme(colorScheme);

    return _buildLightTheme().copyWith(
      colorScheme: colorScheme,
      textTheme: textTheme,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: colorScheme.surface,
      canvasColor: colorScheme.surface,
    );
  }

  // ===========================================================================
  // TEXT THEME BUILDER
  // ===========================================================================

  static TextTheme _buildTextTheme(ColorScheme colorScheme) {
    final base = GoogleFonts.interTextTheme();

    return base.copyWith(
      displayLarge: base.displayLarge?.copyWith(
        fontSize: DesignTokens.sizeDisplayLarge,
        fontWeight: DesignTokens.weightBold,
        letterSpacing: DesignTokens.letterSpacingTight,
        height: DesignTokens.lineHeightTight,
        color: colorScheme.onSurface,
      ),
      displayMedium: base.displayMedium?.copyWith(
        fontSize: DesignTokens.sizeDisplayMedium,
        fontWeight: DesignTokens.weightBold,
        letterSpacing: DesignTokens.letterSpacingTight,
        height: DesignTokens.lineHeightTight,
        color: colorScheme.onSurface,
      ),
      displaySmall: base.displaySmall?.copyWith(
        fontSize: DesignTokens.sizeDisplaySmall,
        fontWeight: DesignTokens.weightBold,
        letterSpacing: DesignTokens.letterSpacingNormal,
        height: DesignTokens.lineHeightTight,
        color: colorScheme.onSurface,
      ),
      headlineLarge: base.headlineLarge?.copyWith(
        fontSize: DesignTokens.sizeHeadlineLarge,
        fontWeight: DesignTokens.weightBold,
        letterSpacing: DesignTokens.letterSpacingNormal,
        height: DesignTokens.lineHeightTight,
        color: colorScheme.onSurface,
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        fontSize: DesignTokens.sizeHeadlineMedium,
        fontWeight: DesignTokens.weightSemiBold,
        letterSpacing: DesignTokens.letterSpacingNormal,
        height: DesignTokens.lineHeightNormal,
        color: colorScheme.onSurface,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        fontSize: DesignTokens.sizeHeadlineSmall,
        fontWeight: DesignTokens.weightSemiBold,
        letterSpacing: DesignTokens.letterSpacingNormal,
        height: DesignTokens.lineHeightNormal,
        color: colorScheme.onSurface,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontSize: DesignTokens.sizeTitleLarge,
        fontWeight: DesignTokens.weightSemiBold,
        letterSpacing: DesignTokens.letterSpacingNormal,
        height: DesignTokens.lineHeightNormal,
        color: colorScheme.onSurface,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontSize: DesignTokens.sizeTitleMedium,
        fontWeight: DesignTokens.weightMedium,
        letterSpacing: DesignTokens.letterSpacingNormal,
        height: DesignTokens.lineHeightNormal,
        color: colorScheme.onSurface,
      ),
      titleSmall: base.titleSmall?.copyWith(
        fontSize: DesignTokens.sizeTitleSmall,
        fontWeight: DesignTokens.weightMedium,
        letterSpacing: DesignTokens.letterSpacingWide,
        height: DesignTokens.lineHeightNormal,
        color: colorScheme.onSurfaceVariant,
      ),
      bodyLarge: base.bodyLarge?.copyWith(
        fontSize: DesignTokens.sizeBodyLarge,
        fontWeight: DesignTokens.weightRegular,
        letterSpacing: DesignTokens.letterSpacingNormal,
        height: DesignTokens.lineHeightNormal,
        color: colorScheme.onSurface,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        fontSize: DesignTokens.sizeBodyMedium,
        fontWeight: DesignTokens.weightRegular,
        letterSpacing: DesignTokens.letterSpacingNormal,
        height: DesignTokens.lineHeightNormal,
        color: colorScheme.onSurface,
      ),
      bodySmall: base.bodySmall?.copyWith(
        fontSize: DesignTokens.sizeBodySmall,
        fontWeight: DesignTokens.weightRegular,
        letterSpacing: DesignTokens.letterSpacingNormal,
        height: DesignTokens.lineHeightNormal,
        color: colorScheme.onSurfaceVariant,
      ),
      labelLarge: base.labelLarge?.copyWith(
        fontSize: DesignTokens.sizeLabelLarge,
        fontWeight: DesignTokens.weightSemiBold,
        letterSpacing: DesignTokens.letterSpacingWide,
        height: DesignTokens.lineHeightNormal,
        color: colorScheme.onSurface,
      ),
      labelMedium: base.labelMedium?.copyWith(
        fontSize: DesignTokens.sizeLabelMedium,
        fontWeight: DesignTokens.weightMedium,
        letterSpacing: DesignTokens.letterSpacingWide,
        height: DesignTokens.lineHeightNormal,
        color: colorScheme.onSurfaceVariant,
      ),
      labelSmall: base.labelSmall?.copyWith(
        fontSize: DesignTokens.sizeLabelSmall,
        fontWeight: DesignTokens.weightMedium,
        letterSpacing: DesignTokens.letterSpacingWide,
        height: DesignTokens.lineHeightNormal,
        color: colorScheme.onSurfaceVariant,
      ),
    ).apply(
      fontFamily: DesignTokens.fontFamilyPrimary,
      bodyColor: colorScheme.onSurface,
      displayColor: colorScheme.onSurface,
    );
  }
}