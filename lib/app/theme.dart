import 'package:flutter/material.dart';

/// Shared colour tokens. Screens take colours from the theme, never from
/// their own constants.
class BuffyColors {
  static const bg = Color(0xFF000000);
  static const surface = Color(0xFF141416);
  static const surfaceRaised = Color(0xFF1E1E22);
  static const divider = Color(0xFF2A2A2F);

  static const text = Color(0xFFF4F4F5);
  static const secondary = Color(0xFFA1A1AA);

  static const success = Color(0xFF4ED39A);
  static const warning = Color(0xFFE6B566);
  static const danger = Color(0xFFE8797B);

  // Fallback body colour for the mascot. The app default is purple.
  static const body = Color(0xFF9B7BD4);

  // Fixed ink and board colours of the pixel art.
  static const ink = Color(0xFF141414);
  static const board = Color(0xFF8E8E8E);
}

/// One body colour for the mascot, plus a readable colour for text and icons
/// placed on top of it.
@immutable
class BuffyAccent {
  final String name;
  final Color color;
  final Color onColor;

  const BuffyAccent(this.name, this.color, this.onColor);

  /// A quiet tint of the accent, for glows and selected pills.
  Color soft([double alpha = 0.16]) => color.withValues(alpha: alpha);
}

/// The eight body colours, in an even 4 x 2 grid.
const List<BuffyAccent> buffyAccents = [
  BuffyAccent('Purple', Color(0xFF9B7BD4), Color(0xFF190F2B)),
  BuffyAccent('Green', Color(0xFF74B955), Color(0xFF10250B)),
  BuffyAccent('Blue', Color(0xFF4FA3D1), Color(0xFF05141D)),
  BuffyAccent('Pink', Color(0xFFE06CA0), Color(0xFF2A0C18)),
  BuffyAccent('Orange', Color(0xFFE08A4F), Color(0xFF2A1405)),
  BuffyAccent('Red', Color(0xFFD9534F), Color(0xFF2A0807)),
  BuffyAccent('Teal', Color(0xFF43BFA8), Color(0xFF04201B)),
  BuffyAccent('Yellow', Color(0xFFD6C24A), Color(0xFF292405)),
];

/// The accent that matches a stored 0xAARRGGBB body colour.
BuffyAccent buffyAccentFor(int argb) {
  for (final accent in buffyAccents) {
    if (accent.color.toARGB32() == argb) return accent;
  }
  return BuffyAccent('Custom', Color(argb), Colors.white);
}

/// Text sizes and weights used across the app.
class BuffyType {
  static const screenTitle = TextStyle(
    fontSize: 28,
    height: 1.15,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    color: BuffyColors.text,
  );
  static const heroName = TextStyle(
    fontSize: 28,
    height: 1.1,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    color: BuffyColors.text,
  );
  static const rowTitle = TextStyle(
    fontSize: 17,
    height: 1.25,
    fontWeight: FontWeight.w600,
    color: BuffyColors.text,
  );
  static const description = TextStyle(
    fontSize: 14,
    height: 1.4,
    fontWeight: FontWeight.w400,
    color: BuffyColors.secondary,
  );
  static const sectionLabel = TextStyle(
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.4,
    color: BuffyColors.secondary,
  );
  static const chip = TextStyle(fontSize: 14, fontWeight: FontWeight.w500);
}

/// Spacing on the 8dp grid.
class BuffySpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

/// Standard motion. Short and calm.
class BuffyMotion {
  static const fast = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 220);
  static const slow = Duration(milliseconds: 300);

  /// True when the system asks apps to reduce motion.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  static Duration of(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;
}

ThemeData buffyTheme(BuffyAccent accent) {
  final scheme = ColorScheme.fromSeed(
    seedColor: accent.color,
    brightness: Brightness.dark,
  ).copyWith(
    primary: accent.color,
    onPrimary: accent.onColor,
    primaryContainer: accent.soft(0.22),
    onPrimaryContainer: accent.color,
    secondary: accent.color,
    onSecondary: accent.onColor,
    surface: BuffyColors.bg,
    onSurface: BuffyColors.text,
    onSurfaceVariant: BuffyColors.secondary,
    surfaceContainerLow: BuffyColors.surface,
    surfaceContainer: BuffyColors.surface,
    surfaceContainerHigh: BuffyColors.surfaceRaised,
    surfaceContainerHighest: BuffyColors.surfaceRaised,
    outline: BuffyColors.divider,
    outlineVariant: BuffyColors.divider,
    error: BuffyColors.danger,
  );

  const textTheme = TextTheme(
    headlineMedium: BuffyType.screenTitle,
    titleLarge: BuffyType.heroName,
    titleMedium: BuffyType.rowTitle,
    bodyLarge: TextStyle(fontSize: 16, height: 1.4, color: BuffyColors.text),
    bodyMedium: TextStyle(fontSize: 14, height: 1.4, color: BuffyColors.text),
    bodySmall: BuffyType.description,
    labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: BuffyColors.bg,
    textTheme: textTheme,
    splashFactory: InkSparkle.splashFactory,
    visualDensity: VisualDensity.standard,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: BuffyType.rowTitle,
      iconTheme: IconThemeData(color: BuffyColors.text),
    ),
    cardTheme: CardThemeData(
      color: BuffyColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    dividerTheme: const DividerThemeData(
      color: BuffyColors.divider,
      thickness: 0.7,
      space: 1,
    ),
    iconTheme: const IconThemeData(color: BuffyColors.secondary, size: 22),
    listTileTheme: const ListTileThemeData(
      textColor: BuffyColors.text,
      iconColor: BuffyColors.secondary,
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      minVerticalPadding: 10,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: BuffyColors.surfaceRaised,
      hintStyle: const TextStyle(color: BuffyColors.secondary, fontSize: 15),
      labelStyle: const TextStyle(color: BuffyColors.secondary),
      helperStyle: const TextStyle(
        color: BuffyColors.secondary,
        fontSize: 12,
        height: 1.3,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: BuffyColors.divider),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: accent.color, width: 1.4),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent.color,
        foregroundColor: accent.onColor,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: accent.color,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: BuffyColors.text,
        minimumSize: const Size(48, 48),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? accent.onColor
            : BuffyColors.secondary,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? accent.color
            : BuffyColors.surfaceRaised,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? accent.color
            : Colors.transparent,
      ),
      checkColor: WidgetStatePropertyAll(accent.onColor),
      side: const BorderSide(color: BuffyColors.secondary, width: 1.6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: BuffyColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 72,
      indicatorColor: accent.soft(0.22),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight:
              states.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w400,
          color: states.contains(WidgetState.selected)
              ? BuffyColors.text
              : BuffyColors.secondary,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? accent.color
              : BuffyColors.secondary,
        ),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: BuffyColors.surface,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: BuffyColors.surface,
      dragHandleColor: BuffyColors.divider,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: BuffyColors.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
      titleTextStyle: BuffyType.rowTitle,
      contentTextStyle: BuffyType.description,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: BuffyColors.surfaceRaised,
      selectedColor: accent.soft(0.22),
      side: const BorderSide(color: BuffyColors.divider),
      labelStyle: BuffyType.chip,
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: BuffyColors.surfaceRaised,
      contentTextStyle: const TextStyle(color: BuffyColors.text, fontSize: 14),
      actionTextColor: accent.color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.all(16),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: accent.color),
    tooltipTheme: const TooltipThemeData(
      decoration: BoxDecoration(
        color: BuffyColors.surfaceRaised,
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      textStyle: TextStyle(color: BuffyColors.text, fontSize: 12),
    ),
  );
}
