import 'package:flutter/material.dart';

class AppPalette {
  final Color scaffold;

  final Color topBarBg;
  final Color topBarBorder;
  final Color topBarTextPrimary;
  final Color topBarTextSecondary;

  final Color sidebarBg;
  final Color sidebarBorder;
  final Color sidebarSelectedBg;
  final Color sidebarText;
  final Color sidebarSubtitle;

  final Color cardBg;
  final Color cardBorder;
  final Color cardBorderStrong;

  final Color softAccentBg;
  final Color softAccentBorder;

  final Color subtleSurface;
  final Color shadow;

  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textOnAccentSoft;

  final Color accent;
  final Color accentDeep;

  final Color highImportanceBgStart;
  final Color highImportanceBgEnd;
  final Color highImportanceBorder;

  final Color taskListGradientStart;
  final Color taskListGradientEnd;
  final Color taskRowSelectedBg;
  final Color taskRowSelectedBorder;
  final Color taskRowBorder;

  final Color bottomNavBg;
  final Color bottomNavBorder;
  final Color bottomNavTabActive;
  final Color bottomNavTabInactive;

  final Color donutTrack;

  final Color descriptionBgStart;
  final Color descriptionBgEnd;

  final Color dialogBg;

  const AppPalette({
    required this.scaffold,
    required this.topBarBg,
    required this.topBarBorder,
    required this.topBarTextPrimary,
    required this.topBarTextSecondary,
    required this.sidebarBg,
    required this.sidebarBorder,
    required this.sidebarSelectedBg,
    required this.sidebarText,
    required this.sidebarSubtitle,
    required this.cardBg,
    required this.cardBorder,
    required this.cardBorderStrong,
    required this.softAccentBg,
    required this.softAccentBorder,
    required this.subtleSurface,
    required this.shadow,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textOnAccentSoft,
    required this.accent,
    required this.accentDeep,
    required this.highImportanceBgStart,
    required this.highImportanceBgEnd,
    required this.highImportanceBorder,
    required this.taskListGradientStart,
    required this.taskListGradientEnd,
    required this.taskRowSelectedBg,
    required this.taskRowSelectedBorder,
    required this.taskRowBorder,
    required this.bottomNavBg,
    required this.bottomNavBorder,
    required this.bottomNavTabActive,
    required this.bottomNavTabInactive,
    required this.donutTrack,
    required this.descriptionBgStart,
    required this.descriptionBgEnd,
    required this.dialogBg,
  });

  static const light = AppPalette(
    scaffold: Color(0xFFD9DCE2),
    topBarBg: Color(0xFFFFFFFF),
    topBarBorder: Color(0xFF9CA3AF),
    topBarTextPrimary: Color(0xFF111827),
    topBarTextSecondary: Color(0xFF4B5563),
    sidebarBg: Color(0xFFF8F9FB),
    sidebarBorder: Color(0xFFECEEF2),
    sidebarSelectedBg: Color(0xFFEFF1F5),
    sidebarText: Color(0xFF0F172A),
    sidebarSubtitle: Color(0xFF9CA3AF),
    cardBg: Color(0xFFFFFFFF),
    cardBorder: Color(0xFF9CA3AF),
    cardBorderStrong: Color(0xFF6B7280),
    softAccentBg: Color(0xFFEAF2FF),
    softAccentBorder: Color(0xFFC9DBF5),
    subtleSurface: Color(0xFFB1B7C0),
    shadow: Color(0x331F2937),
    textPrimary: Color(0xFF111827),
    textSecondary: Color(0xFF4B5563),
    textMuted: Color(0xFF6B7280),
    textOnAccentSoft: Color(0xFF0B3F9C),
    accent: Color(0xFF0B5BD3),
    accentDeep: Color(0xFF0649BC),
    highImportanceBgStart: Color(0xFFFFEFDF),
    highImportanceBgEnd: Color(0xFFFFFFFF),
    highImportanceBorder: Color(0xFFE09A6B),
    taskListGradientStart: Color(0xFFD1D5DB),
    taskListGradientEnd: Color(0xFFFFFFFF),
    taskRowSelectedBg: Color(0xFFEAF2FF),
    taskRowSelectedBorder: Color(0xFFC9DBF5),
    taskRowBorder: Color(0xFF9CA3AF),
    bottomNavBg: Color(0xFFFFFFFF),
    bottomNavBorder: Color(0xFF9CA3AF),
    bottomNavTabActive: Color(0xFF0B5BD3),
    bottomNavTabInactive: Color(0xFF6B7280),
    donutTrack: Color(0xFF9CA3AF),
    descriptionBgStart: Color(0xFFFFFFFF),
    descriptionBgEnd: Color(0xFFD1D5DB),
    dialogBg: Color(0xFFFFFFFF),
  );

  static const dark = AppPalette(
    scaffold: Color(0xFF0B1220),
    topBarBg: Color(0xFF111A2E),
    topBarBorder: Color(0xFF253248),
    topBarTextPrimary: Color(0xFFE6ECF5),
    topBarTextSecondary: Color(0xFF94A3B8),
    sidebarBg: Color(0xFF0A1428),
    sidebarBorder: Color(0xFF1F2C46),
    sidebarSelectedBg: Color(0x33FFFFFF),
    sidebarText: Colors.white,
    sidebarSubtitle: Color(0xFFB6C2D6),
    cardBg: Color(0xFF131C30),
    cardBorder: Color(0xFF2A3A5E),
    cardBorderStrong: Color(0xFF334466),
    softAccentBg: Color(0xFF1B2842),
    softAccentBorder: Color(0xFF2A3A5E),
    subtleSurface: Color(0xFF18223A),
    shadow: Color(0x80000000),
    textPrimary: Color(0xFFE6ECF5),
    textSecondary: Color(0xFFAAB6C8),
    textMuted: Color(0xFF7C8AA1),
    textOnAccentSoft: Color(0xFFB7D2FF),
    accent: Color(0xFF60A5FA),
    accentDeep: Color(0xFF93C5FD),
    highImportanceBgStart: Color(0xFF2A2014),
    highImportanceBgEnd: Color(0xFF15203A),
    highImportanceBorder: Color(0xFFB46B27),
    taskListGradientStart: Color(0xFF142037),
    taskListGradientEnd: Color(0xFF131C30),
    taskRowSelectedBg: Color(0xFF1F2D4D),
    taskRowSelectedBorder: Color(0xFF3B5A8C),
    taskRowBorder: Color(0xFF26334F),
    bottomNavBg: Color(0xFF111A2E),
    bottomNavBorder: Color(0xFF253248),
    bottomNavTabActive: Color(0xFF60A5FA),
    bottomNavTabInactive: Color(0xFF7C8AA1),
    donutTrack: Color(0xFF26334F),
    descriptionBgStart: Color(0xFF18223A),
    descriptionBgEnd: Color(0xFF14203A),
    dialogBg: Color(0xFF131C30),
  );
}

extension AppPaletteX on BuildContext {
  AppPalette get palette {
    final brightness = Theme.of(this).brightness;
    return brightness == Brightness.dark ? AppPalette.dark : AppPalette.light;
  }
}
