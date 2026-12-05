import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class AppColors {
  static const yellow = Color(0xffffc400),
      ink = Color(0xff1f1f1f),
      muted = Color(0xff78808a),
      surface = Color(0xfff6f6f6),
      green = Color(0xff16803c),
      red = Color(0xffdc3b3b),
      blue = Color(0xff287be5),
      amber = Color(0xffb87a00);
}

/// Semantic colours for surfaces and content. Brand constants above stay
/// fixed; page content must use the palette belonging to its current theme.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.dark,
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.surfaceMuted,
    required this.text,
    required this.muted,
    required this.border,
    required this.controlBorder,
    required this.accent,
    required this.onAccent,
    required this.success,
    required this.successSurface,
    required this.warning,
    required this.warningSurface,
    required this.danger,
    required this.dangerSurface,
    required this.info,
    required this.infoSurface,
  });

  final bool dark;
  final Color background,
      surface,
      surfaceRaised,
      surfaceMuted,
      text,
      muted,
      border,
      controlBorder,
      accent,
      onAccent,
      success,
      successSurface,
      warning,
      warningSurface,
      danger,
      dangerSurface,
      info,
      infoSurface;

  static const light = AppPalette(
    dark: false,
    background: Color(0xfff6f7f9),
    surface: Color(0xffffffff),
    surfaceRaised: Color(0xffffffff),
    surfaceMuted: Color(0xffedf1f5),
    text: Color(0xff1f2933),
    muted: Color(0xff596776),
    border: Color(0xffdce3eb),
    controlBorder: Color(0xff68788b),
    accent: Color(0xffffc400),
    onAccent: Color(0xff1f1f1f),
    success: Color(0xff146c43),
    successSurface: Color(0xffe6f4ec),
    warning: Color(0xff805300),
    warningSurface: Color(0xfffff2ce),
    danger: Color(0xffb42335),
    dangerSurface: Color(0xfffce8ec),
    info: Color(0xff185faa),
    infoSurface: Color(0xffe8f1fe),
  );

  static const night = AppPalette(
    dark: true,
    background: Color(0xff14191f),
    surface: Color(0xff1e252d),
    surfaceRaised: Color(0xff27313c),
    surfaceMuted: Color(0xff303b48),
    text: Color(0xfff0f3f7),
    muted: Color(0xffb6c2cf),
    border: Color(0xff495766),
    controlBorder: Color(0xff8293a7),
    accent: Color(0xffffc400),
    onAccent: Color(0xff1f1f1f),
    success: Color(0xff84e1b4),
    successSurface: Color(0xff153d2d),
    warning: Color(0xffffda83),
    warningSurface: Color(0xff45350e),
    danger: Color(0xffffacb5),
    dangerSurface: Color(0xff4d222b),
    info: Color(0xffb2d3ff),
    infoSurface: Color(0xff1b3555),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ??
      (Theme.of(context).brightness == Brightness.dark ? night : light);

  @override
  AppPalette copyWith({
    bool? dark,
    Color? background,
    Color? surface,
    Color? surfaceRaised,
    Color? surfaceMuted,
    Color? text,
    Color? muted,
    Color? border,
    Color? controlBorder,
    Color? accent,
    Color? onAccent,
    Color? success,
    Color? successSurface,
    Color? warning,
    Color? warningSurface,
    Color? danger,
    Color? dangerSurface,
    Color? info,
    Color? infoSurface,
  }) => AppPalette(
    dark: dark ?? this.dark,
    background: background ?? this.background,
    surface: surface ?? this.surface,
    surfaceRaised: surfaceRaised ?? this.surfaceRaised,
    surfaceMuted: surfaceMuted ?? this.surfaceMuted,
    text: text ?? this.text,
    muted: muted ?? this.muted,
    border: border ?? this.border,
    controlBorder: controlBorder ?? this.controlBorder,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    success: success ?? this.success,
    successSurface: successSurface ?? this.successSurface,
    warning: warning ?? this.warning,
    warningSurface: warningSurface ?? this.warningSurface,
    danger: danger ?? this.danger,
    dangerSurface: dangerSurface ?? this.dangerSurface,
    info: info ?? this.info,
    infoSurface: infoSurface ?? this.infoSurface,
  );

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    return AppPalette(
      dark: t < .5 ? dark : other.dark,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      border: Color.lerp(border, other.border, t)!,
      controlBorder: Color.lerp(controlBorder, other.controlBorder, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSurface: Color.lerp(successSurface, other.successSurface, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSurface: Color.lerp(warningSurface, other.warningSurface, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSurface: Color.lerp(dangerSurface, other.dangerSurface, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoSurface: Color.lerp(infoSurface, other.infoSurface, t)!,
    );
  }
}

ThemeData buildTheme(bool dark) {
  final p = dark ? AppPalette.night : AppPalette.light;
  final primary = dark ? p.accent : p.text;
  final scheme = ColorScheme.fromSeed(
    seedColor: p.accent,
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: primary,
    onPrimary: dark ? p.onAccent : p.surface,
    primaryContainer: p.warningSurface,
    onPrimaryContainer: p.warning,
    secondary: p.accent,
    onSecondary: p.onAccent,
    surface: p.surface,
    onSurface: p.text,
    onSurfaceVariant: p.muted,
    surfaceContainer: p.surfaceMuted,
    surfaceContainerHigh: p.surfaceRaised,
    surfaceContainerHighest: p.surfaceRaised,
    surfaceTint: Colors.transparent,
    outline: p.controlBorder,
    outlineVariant: p.border,
    error: p.danger,
    onError: dark ? const Color(0xff47151e) : Colors.white,
    errorContainer: p.dangerSurface,
    onErrorContainer: p.danger,
  );
  final chipText = WidgetStateColor.resolveWith(
    (states) => states.contains(WidgetState.selected) ? p.onAccent : p.text,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Poppins',
    colorScheme: scheme,
    extensions: [p],
    scaffoldBackgroundColor: p.background,
    canvasColor: p.surface,
    disabledColor: p.muted,
    unselectedWidgetColor: p.controlBorder,
    iconTheme: IconThemeData(color: p.text),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.2,
      ),
      headlineMedium: TextStyle(
        fontSize: 25,
        fontWeight: FontWeight.w700,
        letterSpacing: -.8,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -.5,
      ),
      titleMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      bodyMedium: TextStyle(fontSize: 13, height: 1.6),
      bodySmall: TextStyle(fontSize: 11, height: 1.5),
      labelLarge: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    ).apply(bodyColor: p.text, displayColor: p.text),
    appBarTheme: AppBarTheme(
      systemOverlayStyle:
          (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
              .copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: p.background,
                systemNavigationBarIconBrightness: dark
                    ? Brightness.light
                    : Brightness.dark,
              ),
      backgroundColor: p.surface,
      foregroundColor: p.text,
      iconTheme: IconThemeData(color: p.text),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: p.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surfaceRaised,
      labelStyle: TextStyle(color: p.muted),
      hintStyle: TextStyle(color: p.muted),
      helperStyle: TextStyle(color: p.muted),
      errorStyle: TextStyle(color: p.danger),
      floatingLabelStyle: TextStyle(color: primary),
      prefixIconColor: p.muted,
      suffixIconColor: p.muted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.controlBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.controlBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.danger, width: 2),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: primary,
      selectionColor: p.accent.withValues(alpha: .3),
      selectionHandleColor: primary,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primary,
        disabledForegroundColor: p.muted,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: p.text,
        disabledForegroundColor: p.muted,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        disabledBackgroundColor: p.surfaceMuted,
        disabledForegroundColor: p.muted,
        minimumSize: const Size(0, 52),
        textStyle: const TextStyle(
          fontFamily: 'Poppins',
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.text,
        disabledForegroundColor: p.muted,
        side: BorderSide(color: p.controlBorder),
        minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? p.onAccent : p.text,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? p.accent
              : p.surfaceRaised,
        ),
        side: WidgetStatePropertyAll(BorderSide(color: p.controlBorder)),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      checkColor: WidgetStatePropertyAll(dark ? p.onAccent : p.surface),
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? primary
            : Colors.transparent,
      ),
      side: BorderSide(color: p.controlBorder, width: 1.5),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? primary : p.controlBorder,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? p.onAccent : p.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? p.accent : p.surfaceMuted,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? p.accent : p.controlBorder,
      ),
    ),
    listTileTheme: ListTileThemeData(textColor: p.text, iconColor: p.muted),
    dropdownMenuTheme: DropdownMenuThemeData(
      textStyle: TextStyle(color: p.text),
      menuStyle: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(p.surfaceRaised),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surfaceRaised,
      textStyle: TextStyle(color: p.text),
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: 'Poppins',
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: p.text,
      ),
      contentTextStyle: TextStyle(
        fontFamily: 'Poppins',
        fontSize: 13,
        height: 1.6,
        color: p.text,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surfaceRaised,
      modalBackgroundColor: p.surfaceRaised,
      surfaceTintColor: Colors.transparent,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      indicatorColor: p.accent,
      height: 76,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? p.onAccent : p.muted,
        ),
      ),
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(color: p.text, fontSize: 10, fontWeight: FontWeight.w500),
      ),
    ),
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 28),
    chipTheme: ChipThemeData(
      backgroundColor: p.surfaceMuted,
      selectedColor: p.accent,
      secondarySelectedColor: p.accent,
      labelStyle: TextStyle(color: chipText),
      secondaryLabelStyle: TextStyle(color: p.onAccent),
      checkmarkColor: p.onAccent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      side: BorderSide(color: p.controlBorder),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.surfaceRaised,
      contentTextStyle: TextStyle(fontFamily: 'Poppins', color: p.text),
      actionTextColor: primary,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: p.border),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: primary,
      linearTrackColor: p.surfaceMuted,
      circularTrackColor: p.surfaceMuted,
    ),
  );
}
