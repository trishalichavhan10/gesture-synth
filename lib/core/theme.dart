import 'package:material_ui/material_ui.dart';

/// Shared dark Material 3 studio theme tuned for a full-screen video stage.
class AppTheme {
  AppTheme._();

  static const Color background = Color(0xFF05080E);
  static const Color surface = Color(0xFF0E1420);
  static const Color surfaceElevated = Color(0xFF151E2E);
  static const Color glassSurface = Color(0xB80A0F1A);
  static const Color glassHighlight = Color(0x28FFFFFF);
  static const Color border = Color(0xFF233044);
  static const Color borderHighlight = Color(0xFF3A5273);
  static const Color accent = Color(0xFF22F2FF);
  static const Color accentDeep = Color(0xFF0097B2);
  static const Color accentSoft = Color(0xFF7CF7FF);
  static const Color melodyAccent = Color(0xFFFF4FD8);
  static const Color liveGreen = Color(0xFF34D399);
  static const Color stopRed = Color(0xFFFF4D67);
  static const Color textPrimary = Color(0xFFF1F6FC);
  static const Color textMuted = Color(0xFF93A8C1);
  static const double radius = 16.0;
  static const double minTapSize = 48.0;

  static final BorderRadius roundedRadius = BorderRadius.circular(radius);
  static final RoundedRectangleBorder roundedShape = RoundedRectangleBorder(
    borderRadius: roundedRadius,
  );

  static ThemeData get dark {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: accentDeep,
      brightness: Brightness.dark,
    ).copyWith(
      primary: accent,
      onPrimary: const Color(0xFF001C20),
      secondary: accentDeep,
      onSecondary: Colors.white,
      error: stopRed,
      onError: Colors.white,
      surface: surface,
      onSurface: textPrimary,
      surfaceContainerHighest: surfaceElevated,
      outline: border,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: roundedRadius,
          side: const BorderSide(color: border),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xF00D1320),
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: borderHighlight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceElevated,
        isDense: true,
        labelStyle: const TextStyle(
          color: textMuted,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: accent, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(minTapSize, 48),
          shape: roundedShape,
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(minTapSize, minTapSize),
          shape: roundedShape,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceElevated,
        selectedColor: accent.withValues(alpha: 0.18),
        checkmarkColor: accent,
        side: const BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        labelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(minTapSize, 44)),
          visualDensity: VisualDensity.compact,
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          side: const WidgetStatePropertyAll(BorderSide(color: border)),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return accent.withValues(alpha: 0.18);
            }
            return surfaceElevated;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return accent;
            }
            return textMuted;
          }),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: surfaceElevated,
        contentTextStyle: const TextStyle(color: textPrimary),
        actionTextColor: accent,
        shape: RoundedRectangleBorder(
          borderRadius: roundedRadius,
          side: const BorderSide(color: borderHighlight),
        ),
      ),
    );
  }
}
