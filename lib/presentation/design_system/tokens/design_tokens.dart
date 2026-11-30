import 'package:flutter/material.dart';

/// PABILI Design System Tokens
/// Centralized design decisions for consistency across the app

class DesignTokens {
  // ===========================================================================
  // COLOR PALETTE
  // ===========================================================================

  /// Primary Brand Colors - PABILI Green
  static const Color primary50 = Color(0xFFF0FDF4);
  static const Color primary100 = Color(0xFFDCFCE7);
  static const Color primary200 = Color(0xFFBBF7D0);
  static const Color primary300 = Color(0xFF86EFAC);
  static const Color primary400 = Color(0xFF4ADE80);
  static const Color primary500 = Color(0xFF22C55E); // Main brand
  static const Color primary600 = Color(0xFF16A34A);
  static const Color primary700 = Color(0xFF15803D);
  static const Color primary800 = Color(0xFF166534);
  static const Color primary900 = Color(0xFF14532D);
  static const Color primary950 = Color(0xFF052E16);

  /// Secondary - Warm Orange for accents
  static const Color secondary50 = Color(0xFFFFF7ED);
  static const Color secondary100 = Color(0xFFFFEDD5);
  static const Color secondary200 = Color(0xFFFED7AA);
  static const Color secondary300 = Color(0xFFFDBA74);
  static const Color secondary400 = Color(0xFFFB923C);
  static const Color secondary500 = Color(0xFFF97316); // Accent
  static const Color secondary600 = Color(0xFFEA580C);
  static const Color secondary700 = Color(0xFFC2410C);
  static const Color secondary800 = Color(0xFF9A3412);
  static const Color secondary900 = Color(0xFF7C2D12);
  static const Color secondary950 = Color(0xFF431407);

  /// Neutral Grays
  static const Color neutral50 = Color(0xFFFAFAFA);
  static const Color neutral100 = Color(0xFFF5F5F5);
  static const Color neutral200 = Color(0xFFE5E5E5);
  static const Color neutral300 = Color(0xFFD4D4D4);
  static const Color neutral400 = Color(0xFFA3A3A3);
  static const Color neutral500 = Color(0xFF737373);
  static const Color neutral600 = Color(0xFF525252);
  static const Color neutral700 = Color(0xFF404040);
  static const Color neutral800 = Color(0xFF262626);
  static const Color neutral900 = Color(0xFF171717);
  static const Color neutral950 = Color(0xFF0A0A0A);

  /// Semantic Colors
  static const Color success = Color(0xFF10B981);
  static const Color successLight = Color(0xFFD1FAE5);
  static const Color successDark = Color(0xFF065F46);

  static const Color warning = Color(0xFFF59E0B);
  static const Color warningLight = Color(0xFFFEF3C7);
  static const Color warningDark = Color(0xFF92400E);

  static const Color error = Color(0xFFEF4444);
  static const Color errorLight = Color(0xFFFEE2E2);
  static const Color errorDark = Color(0xFF991B1B);

  static const Color info = Color(0xFF3B82F6);
  static const Color infoLight = Color(0xFFDBEAFE);
  static const Color infoDark = Color(0xFF1E40AF);

  // ===========================================================================
  // TYPOGRAPHY
  // ===========================================================================

  static const String fontFamilyPrimary = 'Inter';
  static const String fontFamilyMono = 'JetBrainsMono';

  /// Font Weights
  static const FontWeight weightLight = FontWeight.w300;
  static const FontWeight weightRegular = FontWeight.w400;
  static const FontWeight weightMedium = FontWeight.w500;
  static const FontWeight weightSemiBold = FontWeight.w600;
  static const FontWeight weightBold = FontWeight.w700;

  /// Font Sizes (Material 3 scale)
  static const double sizeDisplayLarge = 57;
  static const double sizeDisplayMedium = 45;
  static const double sizeDisplaySmall = 36;

  static const double sizeHeadlineLarge = 32;
  static const double sizeHeadlineMedium = 28;
  static const double sizeHeadlineSmall = 24;

  static const double sizeTitleLarge = 22;
  static const double sizeTitleMedium = 16;
  static const double sizeTitleSmall = 14;

  static const double sizeBodyLarge = 16;
  static const double sizeBodyMedium = 14;
  static const double sizeBodySmall = 12;

  static const double sizeLabelLarge = 14;
  static const double sizeLabelMedium = 12;
  static const double sizeLabelSmall = 11;

  /// Line Heights
  static const double lineHeightTight = 1.2;
  static const double lineHeightNormal = 1.5;
  static const double lineHeightRelaxed = 1.6;

  /// Letter Spacing
  static const double letterSpacingTight = -0.5;
  static const double letterSpacingNormal = 0;
  static const double letterSpacingWide = 0.5;

  // ===========================================================================
  // SPACING (8px base grid)
  // ===========================================================================

  static const double space0 = 0;
  static const double space1 = 4;
  static const double space2 = 8;
  static const double space3 = 12;
  static const double space4 = 16;
  static const double space5 = 20;
  static const double space6 = 24;
  static const double space7 = 28;
  static const double space8 = 32;
  static const double space10 = 40;
  static const double space12 = 48;
  static const double space16 = 64;
  static const double space20 = 80;
  static const double space24 = 96;

  // ===========================================================================
  // BORDER RADIUS
  // ===========================================================================

  static const double radiusNone = 0;
  static const double radiusXs = 4;
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusXl = 24;
  static const double radiusFull = 9999;

  // ===========================================================================
  // ELEVATION / SHADOWS
  // ===========================================================================

  static const List<BoxShadow> shadowNone = [];

  static const List<BoxShadow> shadowXs = [
    BoxShadow(
      color: Color(0x0A000000),
      offset: Offset(0, 1),
      blurRadius: 2,
      spreadRadius: 0,
    ),
  ];

  static const List<BoxShadow> shadowSm = [
    BoxShadow(
      color: Color(0x0D000000),
      offset: Offset(0, 1),
      blurRadius: 3,
      spreadRadius: 0,
    ),
    BoxShadow(
      color: Color(0x08000000),
      offset: Offset(0, 1),
      blurRadius: 2,
      spreadRadius: -1,
    ),
  ];

  static const List<BoxShadow> shadowMd = [
    BoxShadow(
      color: Color(0x0D000000),
      offset: Offset(0, 4),
      blurRadius: 6,
      spreadRadius: -1,
    ),
    BoxShadow(
      color: Color(0x08000000),
      offset: Offset(0, 2),
      blurRadius: 4,
      spreadRadius: -1,
    ),
  ];

  static const List<BoxShadow> shadowLg = [
    BoxShadow(
      color: Color(0x0D000000),
      offset: Offset(0, 10),
      blurRadius: 15,
      spreadRadius: -3,
    ),
    BoxShadow(
      color: Color(0x08000000),
      offset: Offset(0, 4),
      blurRadius: 6,
      spreadRadius: -2,
    ),
  ];

  static const List<BoxShadow> shadowXl = [
    BoxShadow(
      color: Color(0x0D000000),
      offset: Offset(0, 20),
      blurRadius: 25,
      spreadRadius: -5,
    ),
    BoxShadow(
      color: Color(0x08000000),
      offset: Offset(0, 10),
      blurRadius: 10,
      spreadRadius: -5,
    ),
  ];

  // ===========================================================================
  // ANIMATION
  // ===========================================================================

  static const Duration durationInstant = Duration(milliseconds: 0);
  static const Duration durationFast = Duration(milliseconds: 150);
  static const Duration durationNormal = Duration(milliseconds: 250);
  static const Duration durationSlow = Duration(milliseconds: 350);
  static const Duration durationSlowest = Duration(milliseconds: 500);

  static const Curve curveStandard = Curves.easeInOutCubic;
  static const Curve curveAccelerate = Curves.easeInCubic;
  static const Curve curveDecelerate = Curves.easeOutCubic;
  static const Curve curveEmphasized = Curves.easeInOutBack;

  // ===========================================================================
  // BREAKPOINTS (for responsive design)
  // ===========================================================================

  static const double breakpointXs = 0;
  static const double breakpointSm = 600;
  static const double breakpointMd = 900;
  static const double breakpointLg = 1200;
  static const double breakpointXl = 1536;

  // ===========================================================================
  // COMPONENT SPECIFIC
  // ===========================================================================

  /// App Bar
  static const double appBarHeight = 64;
  static const double appBarHeightCollapsed = 56;

  /// Bottom Nav
  static const double bottomNavHeight = 72;
  static const double bottomNavItemSize = 24;

  /// Buttons
  static const double buttonHeightSm = 36;
  static const double buttonHeightMd = 44;
  static const double buttonHeightLg = 52;
  static const double buttonMinWidth = 64;

  /// Input Fields
  static const double inputHeightSm = 40;
  static const double inputHeightMd = 48;
  static const double inputHeightLg = 56;

  /// Cards
  static const double cardElevation = 1;

  /// List Items
  static const double listItemHeightSm = 48;
  static const double listItemHeightMd = 56;
  static const double listItemHeightLg = 72;

  /// Dividers
  static const double dividerThickness = 1;

  /// Touch Targets (accessibility)
  static const double minTouchTarget = 48;
  static const double minTouchTargetSmall = 40;
}

/// Helper extensions for easy token access
extension DesignTokensExt on BuildContext {
  DesignTokens get tokens => DesignTokens;
}