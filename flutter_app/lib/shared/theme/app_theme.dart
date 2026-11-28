import 'package:flutter/material.dart';

/// Soft pastel Claymorphism palette for both Light and Dark modes.
abstract final class AppPalette {
  // Light pastel clay tokens.
  static const Color backgroundDeep = Color(0xFFEBE7F5);
  static const Color surfaceSolid = Color(0xFFF7F5FC);
  static const Color surfaceElevated = Color(0xFFFFFFFF);
  static const Color borderSubtle = Color(0xFFE3DDF2);
  static const Color borderStrong = Color(0xFFD0C7E8);
  static const Color clayShadowDark = Color(0x24524678);

  static const Color textPrimary = Color(0xFF1F2336);
  static const Color textMuted = Color(0xFF5A617A);
  static const Color textHint = Color(0xFF8B91AA);

  // Dark pastel clay tokens.
  static const Color darkBackgroundDeep = Color(0xFF161622);
  static const Color darkSurfaceSolid = Color(0xFF1E1F2E);
  static const Color darkSurfaceElevated = Color(0xFF26283B);
  static const Color darkBorderSubtle = Color(0xFF31344D);
  static const Color darkBorderStrong = Color(0xFF424666);
  static const Color darkClayShadow = Color(0x4D060710);

  static const Color darkTextPrimary = Color(0xFFEDEBF6);
  static const Color darkTextMuted = Color(0xFFA5A8C2);
  static const Color darkTextHint = Color(0xFF737794);

  // Pastel accents.
  static const Color softPink = Color(0xFFF4B0C7);
  static const Color blue = Color(0xFF9EC2FA);
  static const Color orange = Color(0xFFF8C094);
  static const Color lavender = Color(0xFFC7B8F5);
  static const Color mint = Color(0xFF9BE0BE);
  static const Color coral = Color(0xFFF09AA8);

  // Light semantic inks.
  static const Color success = Color(0xFF197A4F);
  static const Color info = Color(0xFF285BB5);
  static const Color warning = Color(0xFF9E5114);
  static const Color danger = Color(0xFFB32942);
  static const Color pinkInk = Color(0xFF9C2E56);

  // Dark semantic pastel inks (>= 4.5:1 on darkSurfaceSolid).
  static const Color darkSuccess = Color(0xFF82D9B0);
  static const Color darkInfo = Color(0xFF93B8F9);
  static const Color darkWarning = Color(0xFFF5BC8E);
  static const Color darkDanger = Color(0xFFF094A4);
  static const Color darkPinkInk = Color(0xFFF2A7C1);
}

@immutable
class AppClayColors extends ThemeExtension<AppClayColors> {
  const AppClayColors({
    required this.panelSurface,
    required this.panelElevated,
    required this.panelBorder,
    required this.panelBorderStrong,
    required this.clayShadow,
    required this.dropdownSurface,
    required this.sendBorder,
    required this.successInk,
    required this.infoInk,
    required this.warningInk,
    required this.dangerInk,
    required this.pinkInk,
  });

  final Color panelSurface;
  final Color panelElevated;
  final Color panelBorder;
  final Color panelBorderStrong;
  final Color clayShadow;
  final Color dropdownSurface;
  final Color sendBorder;
  final Color successInk;
  final Color infoInk;
  final Color warningInk;
  final Color dangerInk;
  final Color pinkInk;

  static const light = AppClayColors(
    panelSurface: AppPalette.surfaceSolid,
    panelElevated: AppPalette.surfaceElevated,
    panelBorder: AppPalette.borderSubtle,
    panelBorderStrong: AppPalette.borderStrong,
    clayShadow: AppPalette.clayShadowDark,
    dropdownSurface: Colors.white,
    sendBorder: Color(0xFF3662BA),
    successInk: AppPalette.success,
    infoInk: AppPalette.info,
    warningInk: AppPalette.warning,
    dangerInk: AppPalette.danger,
    pinkInk: AppPalette.pinkInk,
  );

  static const dark = AppClayColors(
    panelSurface: AppPalette.darkSurfaceSolid,
    panelElevated: AppPalette.darkSurfaceElevated,
    panelBorder: AppPalette.darkBorderSubtle,
    panelBorderStrong: AppPalette.darkBorderStrong,
    clayShadow: AppPalette.darkClayShadow,
    dropdownSurface: AppPalette.darkSurfaceElevated,
    sendBorder: Color(0xFF6A94EB),
    successInk: AppPalette.darkSuccess,
    infoInk: AppPalette.darkInfo,
    warningInk: AppPalette.darkWarning,
    dangerInk: AppPalette.darkDanger,
    pinkInk: AppPalette.darkPinkInk,
  );

  @override
  AppClayColors copyWith({
    Color? panelSurface,
    Color? panelElevated,
    Color? panelBorder,
    Color? panelBorderStrong,
    Color? clayShadow,
    Color? dropdownSurface,
    Color? sendBorder,
    Color? successInk,
    Color? infoInk,
    Color? warningInk,
    Color? dangerInk,
    Color? pinkInk,
  }) {
    return AppClayColors(
      panelSurface: panelSurface ?? this.panelSurface,
      panelElevated: panelElevated ?? this.panelElevated,
      panelBorder: panelBorder ?? this.panelBorder,
      panelBorderStrong: panelBorderStrong ?? this.panelBorderStrong,
      clayShadow: clayShadow ?? this.clayShadow,
      dropdownSurface: dropdownSurface ?? this.dropdownSurface,
      sendBorder: sendBorder ?? this.sendBorder,
      successInk: successInk ?? this.successInk,
      infoInk: infoInk ?? this.infoInk,
      warningInk: warningInk ?? this.warningInk,
      dangerInk: dangerInk ?? this.dangerInk,
      pinkInk: pinkInk ?? this.pinkInk,
    );
  }

  @override
  AppClayColors lerp(ThemeExtension<AppClayColors>? other, double t) {
    if (other is! AppClayColors) return this;
    return AppClayColors(
      panelSurface: Color.lerp(panelSurface, other.panelSurface, t)!,
      panelElevated: Color.lerp(panelElevated, other.panelElevated, t)!,
      panelBorder: Color.lerp(panelBorder, other.panelBorder, t)!,
      panelBorderStrong: Color.lerp(
        panelBorderStrong,
        other.panelBorderStrong,
        t,
      )!,
      clayShadow: Color.lerp(clayShadow, other.clayShadow, t)!,
      dropdownSurface: Color.lerp(dropdownSurface, other.dropdownSurface, t)!,
      sendBorder: Color.lerp(sendBorder, other.sendBorder, t)!,
      successInk: Color.lerp(successInk, other.successInk, t)!,
      infoInk: Color.lerp(infoInk, other.infoInk, t)!,
      warningInk: Color.lerp(warningInk, other.warningInk, t)!,
      dangerInk: Color.lerp(dangerInk, other.dangerInk, t)!,
      pinkInk: Color.lerp(pinkInk, other.pinkInk, t)!,
    );
  }
}

extension AppClayContext on BuildContext {
  AppClayColors get clay =>
      Theme.of(this).extension<AppClayColors>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? AppClayColors.dark
          : AppClayColors.light);
}

abstract final class AppTheme {
  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xFF4778D6),
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFE2ECFF),
      onPrimaryContainer: Color(0xFF14274E),
      secondary: Color(0xFFD46B92),
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFFCE6EE),
      onSecondaryContainer: Color(0xFF471629),
      tertiary: Color(0xFFD67E3E),
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFFDECE0),
      onTertiaryContainer: Color(0xFF472309),
      error: AppPalette.danger,
      onError: Colors.white,
      errorContainer: Color(0xFFFDE5E9),
      onErrorContainer: Color(0xFF5C101E),
      surface: AppPalette.surfaceSolid,
      onSurface: AppPalette.textPrimary,
      onSurfaceVariant: AppPalette.textMuted,
      surfaceContainerLowest: Color(0xFFFFFFFF),
      surfaceContainerLow: Color(0xFFF7F5FC),
      surfaceContainer: Color(0xFFF1EDF9),
      surfaceContainerHigh: Color(0xFFEAE4F5),
      surfaceContainerHighest: Color(0xFFE2DAF0),
      outline: AppPalette.borderStrong,
      outlineVariant: AppPalette.borderSubtle,
      shadow: Color(0xFF524678),
      scrim: Colors.black,
      inverseSurface: AppPalette.textPrimary,
      onInverseSurface: Colors.white,
      inversePrimary: AppPalette.blue,
    );

    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppPalette.borderSubtle, width: 2),
    );

    final softPinkHover = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.hovered)) {
        return AppPalette.softPink.withValues(alpha: 0.20);
      }
      if (states.contains(WidgetState.pressed)) {
        return AppPalette.softPink.withValues(alpha: 0.28);
      }
      return null;
    });

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppPalette.backgroundDeep,
      canvasColor: AppPalette.surfaceElevated,
      dividerColor: AppPalette.borderSubtle,
      hoverColor: AppPalette.softPink.withValues(alpha: 0.16),
      highlightColor: AppPalette.softPink.withValues(alpha: 0.18),
      splashColor: AppPalette.softPink.withValues(alpha: 0.22),
      extensions: const [AppClayColors.light],
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        hintStyle: const TextStyle(color: AppPalette.textHint),
        labelStyle: const TextStyle(color: AppPalette.textMuted),
        helperStyle: const TextStyle(color: AppPalette.textMuted),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        disabledBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(color: Color(0xFFECE8F5), width: 2),
        ),
        focusedBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(color: Color(0xFF5F8FE8), width: 2.5),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppPalette.textPrimary,
        unselectedLabelColor: AppPalette.textMuted,
        overlayColor: softPinkHover,
        indicator: UnderlineTabIndicator(
          borderRadius: BorderRadius.circular(3),
          borderSide: const BorderSide(color: Color(0xFFD46B92), width: 3),
        ),
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          overlayColor: softPinkHover,
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          side: WidgetStateProperty.all(
            const BorderSide(color: AppPalette.borderSubtle, width: 2),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const Color(0xFFE2ECFF);
            }
            return Colors.white;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const Color(0xFF14274E);
            }
            return AppPalette.textMuted;
          }),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStateProperty.all(Colors.white),
          surfaceTintColor: WidgetStateProperty.all(Colors.transparent),
          elevation: WidgetStateProperty.all(8),
          shadowColor: WidgetStateProperty.all(AppPalette.clayShadowDark),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppPalette.borderSubtle, width: 2),
            ),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: AppPalette.clayShadowDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppPalette.borderSubtle, width: 2),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppPalette.surfaceSolid,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppPalette.borderStrong, width: 2.5),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppPalette.textPrimary,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppPalette.textPrimary,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: const TextStyle(color: Colors.white, fontSize: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF4778D6),
          foregroundColor: Colors.white,
          elevation: 0,
          overlayColor: AppPalette.softPink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppPalette.textPrimary,
          backgroundColor: Colors.white,
          overlayColor: AppPalette.softPink,
          side: const BorderSide(color: AppPalette.borderSubtle, width: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(overlayColor: AppPalette.softPink),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(overlayColor: AppPalette.softPink),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return AppPalette.textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFFD46B92);
          }
          return const Color(0xFFE3DDF2);
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF4778D6);
          }
          return Colors.white;
        }),
        checkColor: WidgetStateProperty.all(Colors.white),
        side: const BorderSide(color: AppPalette.borderStrong, width: 2),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: Color(0xFFD46B92),
        linearTrackColor: Color(0xFFE3DDF2),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(AppPalette.borderStrong),
        radius: const Radius.circular(12),
      ),
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppPalette.blue,
      onPrimary: Color(0xFF101B36),
      primaryContainer: Color(0xFF283454),
      onPrimaryContainer: Color(0xFFE0EBFF),
      secondary: AppPalette.softPink,
      onSecondary: Color(0xFF331120),
      secondaryContainer: Color(0xFF3A2538),
      onSecondaryContainer: Color(0xFFFCE6EE),
      tertiary: AppPalette.orange,
      onTertiary: Color(0xFF331C0A),
      tertiaryContainer: Color(0xFF382820),
      onTertiaryContainer: Color(0xFFFDECE0),
      error: AppPalette.darkDanger,
      onError: Color(0xFF380D16),
      errorContainer: Color(0xFF3B202C),
      onErrorContainer: Color(0xFFFEDCE2),
      surface: AppPalette.darkSurfaceSolid,
      onSurface: AppPalette.darkTextPrimary,
      onSurfaceVariant: AppPalette.darkTextMuted,
      surfaceContainerLowest: Color(0xFF191A27),
      surfaceContainerLow: AppPalette.darkSurfaceSolid,
      surfaceContainer: AppPalette.darkSurfaceElevated,
      surfaceContainerHigh: Color(0xFF2E3147),
      surfaceContainerHighest: Color(0xFF373B54),
      outline: AppPalette.darkBorderStrong,
      outlineVariant: AppPalette.darkBorderSubtle,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: AppPalette.darkTextPrimary,
      onInverseSurface: AppPalette.darkBackgroundDeep,
      inversePrimary: Color(0xFF4778D6),
    );

    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(
        color: AppPalette.darkBorderSubtle,
        width: 2,
      ),
    );

    final softPinkHover = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.hovered)) {
        return AppPalette.softPink.withValues(alpha: 0.16);
      }
      if (states.contains(WidgetState.pressed)) {
        return AppPalette.softPink.withValues(alpha: 0.24);
      }
      return null;
    });

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppPalette.darkBackgroundDeep,
      canvasColor: AppPalette.darkSurfaceElevated,
      dividerColor: AppPalette.darkBorderSubtle,
      hoverColor: AppPalette.softPink.withValues(alpha: 0.14),
      highlightColor: AppPalette.softPink.withValues(alpha: 0.16),
      splashColor: AppPalette.softPink.withValues(alpha: 0.20),
      extensions: const [AppClayColors.dark],
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppPalette.darkSurfaceElevated,
        hintStyle: const TextStyle(color: AppPalette.darkTextHint),
        labelStyle: const TextStyle(color: AppPalette.darkTextMuted),
        helperStyle: const TextStyle(color: AppPalette.darkTextMuted),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        disabledBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(color: Color(0xFF272A3E), width: 2),
        ),
        focusedBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(color: AppPalette.blue, width: 2.5),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppPalette.darkTextPrimary,
        unselectedLabelColor: AppPalette.darkTextMuted,
        overlayColor: softPinkHover,
        indicator: UnderlineTabIndicator(
          borderRadius: BorderRadius.circular(3),
          borderSide: const BorderSide(color: AppPalette.softPink, width: 3),
        ),
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          overlayColor: softPinkHover,
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          side: WidgetStateProperty.all(
            const BorderSide(color: AppPalette.darkBorderSubtle, width: 2),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const Color(0xFF2B3859);
            }
            return AppPalette.darkSurfaceElevated;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const Color(0xFFE0EBFF);
            }
            return AppPalette.darkTextMuted;
          }),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStateProperty.all(
            AppPalette.darkSurfaceElevated,
          ),
          surfaceTintColor: WidgetStateProperty.all(Colors.transparent),
          elevation: WidgetStateProperty.all(8),
          shadowColor: WidgetStateProperty.all(AppPalette.darkClayShadow),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(
                color: AppPalette.darkBorderSubtle,
                width: 2,
              ),
            ),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppPalette.darkSurfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: AppPalette.darkClayShadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppPalette.darkBorderSubtle, width: 2),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppPalette.darkSurfaceSolid,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(
            color: AppPalette.darkBorderStrong,
            width: 2.5,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppPalette.darkSurfaceElevated,
        contentTextStyle: const TextStyle(color: AppPalette.darkTextPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppPalette.darkBorderStrong, width: 1.5),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppPalette.darkSurfaceElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppPalette.darkBorderStrong),
        ),
        textStyle: const TextStyle(
          color: AppPalette.darkTextPrimary,
          fontSize: 12,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF4778D6),
          foregroundColor: Colors.white,
          elevation: 0,
          overlayColor: AppPalette.softPink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppPalette.darkTextPrimary,
          backgroundColor: AppPalette.darkSurfaceElevated,
          overlayColor: AppPalette.softPink,
          side: const BorderSide(color: AppPalette.darkBorderSubtle, width: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(overlayColor: AppPalette.softPink),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(overlayColor: AppPalette.softPink),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF2E121D);
          }
          return AppPalette.darkTextMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppPalette.softPink;
          }
          return AppPalette.darkSurfaceElevated;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppPalette.blue;
          }
          return AppPalette.darkSurfaceElevated;
        }),
        checkColor: WidgetStateProperty.all(const Color(0xFF101B36)),
        side: const BorderSide(color: AppPalette.darkBorderStrong, width: 2),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppPalette.softPink,
        linearTrackColor: AppPalette.darkSurfaceElevated,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(AppPalette.darkBorderStrong),
        radius: const Radius.circular(12),
      ),
    );
  }
}
