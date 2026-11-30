import 'package:flutter/material.dart';

/// Neumorphism palette with Royal Blue (#2255D6) and Nitro Orange (#FF5A1F)
/// accents for both Light (#E6EBF2) and Dark (#1E222D) modes.
abstract final class AppPalette {
  // Brand & Primary Accents.
  static const Color royalBlue = Color(0xFF2255D6);
  static const Color royalBlueLight = Color(0xFF5A8BFF);
  static const Color nitroOrange = Color(0xFFFF5A1F);
  static const Color nitroOrangeHover = Color(0xFFFF723F);

  // Light mode: Soft Cool Grey Neumorphism canvas & raised/inset surfaces.
  static const Color backgroundDeep = Color(0xFFE6EBF2);
  static const Color surfaceSolid = Color(0xFFE6EBF2);
  static const Color surfaceElevated = Color(0xFFEDF1F7);
  static const Color surfaceInset = Color(0xFFDCE3EE);
  static const Color borderSubtle = Color(0xFFD4DCE8);
  static const Color borderStrong = Color(0xFFC2CDDE);
  static const Color neuLightShadowLight = Color(0xFAFFFFFF);
  static const Color clayShadowDark = Color(0xFFB8C4D4);

  static const Color textPrimary = Color(0xFF1A2233);
  static const Color textMuted = Color(0xFF5A657A);
  static const Color textHint = Color(0xFF8A94A8);

  // Dark mode: Deep Nocturnal Slate Neumorphism canvas & raised/inset surfaces.
  static const Color darkBackgroundDeep = Color(0xFF1E222D);
  static const Color darkSurfaceSolid = Color(0xFF1E222D);
  static const Color darkSurfaceElevated = Color(0xFF252A38);
  static const Color darkSurfaceInset = Color(0xFF151821);
  static const Color darkBorderSubtle = Color(0xFF2C3242);
  static const Color darkBorderStrong = Color(0xFF3A4256);
  static const Color darkNeuLightShadow = Color(0xB82D3447);
  static const Color darkClayShadow = Color(0xE60E1118);

  static const Color darkTextPrimary = Color(0xFFEEF1F7);
  static const Color darkTextMuted = Color(0xFF9BA4B8);
  static const Color darkTextHint = Color(0xFF687185);

  // Supporting accents.
  static const Color softPink = Color(0xFFF4B0C7);
  static const Color blue = Color(0xFF5A8BFF);
  static const Color orange = Color(0xFFFF7A45);
  static const Color lavender = Color(0xFFC7B8F5);
  static const Color mint = Color(0xFF9BE0BE);
  static const Color coral = Color(0xFFF09AA8);

  // Light semantic inks.
  static const Color success = Color(0xFF16804B);
  static const Color info = royalBlue;
  static const Color warning = Color(0xFFD9480F);
  static const Color danger = Color(0xFFD9304E);
  static const Color pinkInk = Color(0xFF9C2E56);

  // Dark semantic inks (>= 4.5:1 on darkSurfaceSolid).
  static const Color darkSuccess = Color(0xFF4ADE80);
  static const Color darkInfo = Color(0xFF7AA2FF);
  static const Color darkWarning = Color(0xFFFF8757);
  static const Color darkDanger = Color(0xFFF87171);
  static const Color darkPinkInk = Color(0xFFF2A7C1);
}

@immutable
class AppClayColors extends ThemeExtension<AppClayColors> {
  const AppClayColors({
    required this.panelSurface,
    required this.panelElevated,
    required this.panelInset,
    required this.panelBorder,
    required this.panelBorderStrong,
    required this.neuLightShadow,
    required this.clayShadow,
    required this.dropdownSurface,
    required this.sendBorder,
    required this.royalBlue,
    required this.nitroOrange,
    required this.successInk,
    required this.infoInk,
    required this.warningInk,
    required this.dangerInk,
    required this.pinkInk,
  });

  final Color panelSurface;
  final Color panelElevated;
  final Color panelInset;
  final Color panelBorder;
  final Color panelBorderStrong;
  final Color neuLightShadow;
  final Color clayShadow;
  final Color dropdownSurface;
  final Color sendBorder;
  final Color royalBlue;
  final Color nitroOrange;
  final Color successInk;
  final Color infoInk;
  final Color warningInk;
  final Color dangerInk;
  final Color pinkInk;

  static const light = AppClayColors(
    panelSurface: AppPalette.surfaceSolid,
    panelElevated: AppPalette.surfaceElevated,
    panelInset: AppPalette.surfaceInset,
    panelBorder: AppPalette.borderSubtle,
    panelBorderStrong: AppPalette.borderStrong,
    neuLightShadow: AppPalette.neuLightShadowLight,
    clayShadow: AppPalette.clayShadowDark,
    dropdownSurface: AppPalette.surfaceElevated,
    sendBorder: AppPalette.nitroOrange,
    royalBlue: AppPalette.royalBlue,
    nitroOrange: AppPalette.nitroOrange,
    successInk: AppPalette.success,
    infoInk: AppPalette.info,
    warningInk: AppPalette.warning,
    dangerInk: AppPalette.danger,
    pinkInk: AppPalette.pinkInk,
  );

  static const dark = AppClayColors(
    panelSurface: AppPalette.darkSurfaceSolid,
    panelElevated: AppPalette.darkSurfaceElevated,
    panelInset: AppPalette.darkSurfaceInset,
    panelBorder: AppPalette.darkBorderSubtle,
    panelBorderStrong: AppPalette.darkBorderStrong,
    neuLightShadow: AppPalette.darkNeuLightShadow,
    clayShadow: AppPalette.darkClayShadow,
    dropdownSurface: AppPalette.darkSurfaceElevated,
    sendBorder: AppPalette.nitroOrange,
    royalBlue: AppPalette.royalBlueLight,
    nitroOrange: AppPalette.nitroOrange,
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
    Color? panelInset,
    Color? panelBorder,
    Color? panelBorderStrong,
    Color? neuLightShadow,
    Color? clayShadow,
    Color? dropdownSurface,
    Color? sendBorder,
    Color? royalBlue,
    Color? nitroOrange,
    Color? successInk,
    Color? infoInk,
    Color? warningInk,
    Color? dangerInk,
    Color? pinkInk,
  }) {
    return AppClayColors(
      panelSurface: panelSurface ?? this.panelSurface,
      panelElevated: panelElevated ?? this.panelElevated,
      panelInset: panelInset ?? this.panelInset,
      panelBorder: panelBorder ?? this.panelBorder,
      panelBorderStrong: panelBorderStrong ?? this.panelBorderStrong,
      neuLightShadow: neuLightShadow ?? this.neuLightShadow,
      clayShadow: clayShadow ?? this.clayShadow,
      dropdownSurface: dropdownSurface ?? this.dropdownSurface,
      sendBorder: sendBorder ?? this.sendBorder,
      royalBlue: royalBlue ?? this.royalBlue,
      nitroOrange: nitroOrange ?? this.nitroOrange,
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
      panelInset: Color.lerp(panelInset, other.panelInset, t)!,
      panelBorder: Color.lerp(panelBorder, other.panelBorder, t)!,
      panelBorderStrong: Color.lerp(
        panelBorderStrong,
        other.panelBorderStrong,
        t,
      )!,
      neuLightShadow: Color.lerp(neuLightShadow, other.neuLightShadow, t)!,
      clayShadow: Color.lerp(clayShadow, other.clayShadow, t)!,
      dropdownSurface: Color.lerp(dropdownSurface, other.dropdownSurface, t)!,
      sendBorder: Color.lerp(sendBorder, other.sendBorder, t)!,
      royalBlue: Color.lerp(royalBlue, other.royalBlue, t)!,
      nitroOrange: Color.lerp(nitroOrange, other.nitroOrange, t)!,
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
      primary: AppPalette.royalBlue,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFDCE6FA),
      onPrimaryContainer: Color(0xFF102868),
      secondary: AppPalette.nitroOrange,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFFFE5DB),
      onSecondaryContainer: Color(0xFF6B1D00),
      tertiary: AppPalette.nitroOrange,
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFFFE5DB),
      onTertiaryContainer: Color(0xFF6B1D00),
      error: AppPalette.danger,
      onError: Colors.white,
      errorContainer: Color(0xFFFDE7EB),
      onErrorContainer: Color(0xFF5C101E),
      surface: AppPalette.surfaceSolid,
      onSurface: AppPalette.textPrimary,
      onSurfaceVariant: AppPalette.textMuted,
      surfaceContainerLowest: AppPalette.surfaceElevated,
      surfaceContainerLow: AppPalette.surfaceElevated,
      surfaceContainer: AppPalette.surfaceSolid,
      surfaceContainerHigh: AppPalette.surfaceInset,
      surfaceContainerHighest: Color(0xFFD2DAE6),
      outline: AppPalette.borderStrong,
      outlineVariant: AppPalette.borderSubtle,
      shadow: AppPalette.clayShadowDark,
      scrim: Colors.black,
      inverseSurface: AppPalette.textPrimary,
      onInverseSurface: Colors.white,
      inversePrimary: AppPalette.royalBlueLight,
    );

    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppPalette.borderSubtle),
    );

    final softHover = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.hovered)) {
        return AppPalette.royalBlue.withValues(alpha: 0.08);
      }
      if (states.contains(WidgetState.pressed)) {
        return AppPalette.royalBlue.withValues(alpha: 0.14);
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
      hoverColor: AppPalette.royalBlue.withValues(alpha: 0.07),
      highlightColor: AppPalette.royalBlue.withValues(alpha: 0.10),
      splashColor: AppPalette.royalBlue.withValues(alpha: 0.14),
      extensions: const [AppClayColors.light],
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppPalette.surfaceInset,
        hintStyle: const TextStyle(color: AppPalette.textHint),
        labelStyle: const TextStyle(color: AppPalette.textMuted),
        helperStyle: const TextStyle(color: AppPalette.textMuted),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        disabledBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(color: AppPalette.borderSubtle),
        ),
        focusedBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(color: AppPalette.royalBlue, width: 1.6),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppPalette.textPrimary,
        unselectedLabelColor: AppPalette.textMuted,
        overlayColor: softHover,
        indicator: UnderlineTabIndicator(
          borderRadius: BorderRadius.circular(2),
          borderSide: const BorderSide(color: AppPalette.royalBlue, width: 2.5),
        ),
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          overlayColor: softHover,
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          side: WidgetStateProperty.all(
            const BorderSide(color: AppPalette.borderSubtle),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const Color(0xFFDCE6FA);
            }
            return AppPalette.surfaceElevated;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return AppPalette.royalBlue;
            }
            return AppPalette.textMuted;
          }),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStateProperty.all(AppPalette.surfaceElevated),
          surfaceTintColor: WidgetStateProperty.all(Colors.transparent),
          elevation: WidgetStateProperty.all(8),
          shadowColor: WidgetStateProperty.all(AppPalette.clayShadowDark),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppPalette.borderSubtle),
            ),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppPalette.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: AppPalette.clayShadowDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppPalette.borderSubtle),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppPalette.surfaceSolid,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppPalette.borderSubtle),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppPalette.textPrimary,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppPalette.textPrimary,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: const TextStyle(color: Colors.white, fontSize: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppPalette.nitroOrange,
          foregroundColor: Colors.white,
          elevation: 0,
          overlayColor: Colors.white.withValues(alpha: 0.16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppPalette.royalBlue,
          backgroundColor: AppPalette.surfaceElevated,
          overlayColor: AppPalette.royalBlue.withValues(alpha: 0.10),
          side: const BorderSide(color: AppPalette.borderSubtle),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppPalette.royalBlue,
          overlayColor: AppPalette.royalBlue.withValues(alpha: 0.10),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          overlayColor: AppPalette.royalBlue.withValues(alpha: 0.10),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return AppPalette.textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppPalette.royalBlue;
          }
          return AppPalette.surfaceInset;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppPalette.royalBlue;
          }
          return AppPalette.surfaceElevated;
        }),
        checkColor: WidgetStateProperty.all(Colors.white),
        side: const BorderSide(color: AppPalette.borderStrong, width: 1.5),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppPalette.nitroOrange,
        linearTrackColor: AppPalette.surfaceInset,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(AppPalette.borderStrong),
        radius: const Radius.circular(8),
      ),
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppPalette.royalBlueLight,
      onPrimary: Color(0xFF0A1638),
      primaryContainer: Color(0xFF1F2F56),
      onPrimaryContainer: Color(0xFFDCE6FA),
      secondary: AppPalette.nitroOrange,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFF472116),
      onSecondaryContainer: Color(0xFFFFD9CC),
      tertiary: AppPalette.nitroOrange,
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFF472116),
      onTertiaryContainer: Color(0xFFFFD9CC),
      error: AppPalette.darkDanger,
      onError: Color(0xFF380D16),
      errorContainer: Color(0xFF381E29),
      onErrorContainer: Color(0xFFFEDCE2),
      surface: AppPalette.darkSurfaceSolid,
      onSurface: AppPalette.darkTextPrimary,
      onSurfaceVariant: AppPalette.darkTextMuted,
      surfaceContainerLowest: AppPalette.darkSurfaceElevated,
      surfaceContainerLow: AppPalette.darkSurfaceElevated,
      surfaceContainer: AppPalette.darkSurfaceSolid,
      surfaceContainerHigh: AppPalette.darkSurfaceInset,
      surfaceContainerHighest: Color(0xFF2E3546),
      outline: AppPalette.darkBorderStrong,
      outlineVariant: AppPalette.darkBorderSubtle,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: AppPalette.darkTextPrimary,
      onInverseSurface: AppPalette.darkBackgroundDeep,
      inversePrimary: AppPalette.royalBlue,
    );

    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppPalette.darkBorderSubtle),
    );

    final softHover = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.hovered)) {
        return AppPalette.royalBlueLight.withValues(alpha: 0.12);
      }
      if (states.contains(WidgetState.pressed)) {
        return AppPalette.royalBlueLight.withValues(alpha: 0.20);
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
      hoverColor: AppPalette.royalBlueLight.withValues(alpha: 0.10),
      highlightColor: AppPalette.royalBlueLight.withValues(alpha: 0.12),
      splashColor: AppPalette.royalBlueLight.withValues(alpha: 0.16),
      extensions: const [AppClayColors.dark],
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppPalette.darkSurfaceInset,
        hintStyle: const TextStyle(color: AppPalette.darkTextHint),
        labelStyle: const TextStyle(color: AppPalette.darkTextMuted),
        helperStyle: const TextStyle(color: AppPalette.darkTextMuted),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        disabledBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(color: AppPalette.darkBorderSubtle),
        ),
        focusedBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(
            color: AppPalette.royalBlueLight,
            width: 1.6,
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppPalette.darkTextPrimary,
        unselectedLabelColor: AppPalette.darkTextMuted,
        overlayColor: softHover,
        indicator: UnderlineTabIndicator(
          borderRadius: BorderRadius.circular(2),
          borderSide: const BorderSide(
            color: AppPalette.royalBlueLight,
            width: 2.5,
          ),
        ),
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          overlayColor: softHover,
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          side: WidgetStateProperty.all(
            const BorderSide(color: AppPalette.darkBorderSubtle),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const Color(0xFF1F2F56);
            }
            return AppPalette.darkSurfaceElevated;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const Color(0xFFDCE6FA);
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
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppPalette.darkBorderSubtle),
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
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppPalette.darkBorderSubtle),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppPalette.darkSurfaceSolid,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppPalette.darkBorderSubtle),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppPalette.darkSurfaceElevated,
        contentTextStyle: const TextStyle(color: AppPalette.darkTextPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppPalette.darkBorderSubtle),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppPalette.darkSurfaceElevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppPalette.darkBorderSubtle),
        ),
        textStyle: const TextStyle(
          color: AppPalette.darkTextPrimary,
          fontSize: 12,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppPalette.nitroOrange,
          foregroundColor: Colors.white,
          elevation: 0,
          overlayColor: Colors.white.withValues(alpha: 0.16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppPalette.royalBlueLight,
          backgroundColor: AppPalette.darkSurfaceElevated,
          overlayColor: AppPalette.royalBlueLight.withValues(alpha: 0.12),
          side: const BorderSide(color: AppPalette.darkBorderSubtle),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppPalette.royalBlueLight,
          overlayColor: AppPalette.royalBlueLight.withValues(alpha: 0.12),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          overlayColor: AppPalette.royalBlueLight.withValues(alpha: 0.12),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return AppPalette.darkTextMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppPalette.royalBlue;
          }
          return AppPalette.darkSurfaceInset;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppPalette.royalBlue;
          }
          return AppPalette.darkSurfaceElevated;
        }),
        checkColor: WidgetStateProperty.all(Colors.white),
        side: const BorderSide(color: AppPalette.darkBorderStrong, width: 1.5),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppPalette.nitroOrange,
        linearTrackColor: AppPalette.darkSurfaceInset,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(AppPalette.darkBorderStrong),
        radius: const Radius.circular(8),
      ),
    );
  }
}
