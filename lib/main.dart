import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/auth/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/extenzy_auth_service.dart';
import 'services/native_notification_service.dart';
import 'theme/app_palette.dart';
import 'theme/theme_controller.dart';

final themeController = ThemeController();

const _kOnboardingDoneKey = 'onboarding.completed_v2';

class _AppGate extends StatefulWidget {
  const _AppGate();

  @override
  State<_AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<_AppGate> {
  bool? _onboarded;
  bool _authReady = false;

  @override
  void initState() {
    super.initState();
    _load();
    ExtenzyAuthService.instance.addListener(_onAuthChanged);
  }

  @override
  void dispose() {
    ExtenzyAuthService.instance.removeListener(_onAuthChanged);
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    await ExtenzyAuthService.instance.initialize();
    if (!mounted) return;
    setState(() {
      _onboarded = prefs.getBool(_kOnboardingDoneKey) ?? false;
      _authReady = true;
    });
  }

  void _onAuthChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _markDone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kOnboardingDoneKey, true);
    if (!mounted) return;
    setState(() => _onboarded = true);
  }

  @override
  Widget build(BuildContext context) {
    final onboarded = _onboarded;
    if (onboarded == null || !_authReady) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (!onboarded) {
      return OnboardingScreen(onDone: _markDone);
    }
    if (!ExtenzyAuthService.instance.isAuthenticated) {
      return const LoginScreen();
    }
    return const HomeScreen();
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  await initializeDateFormatting();
  await themeController.load();
  await NativeNotificationService.instance.initialize();
  runApp(const TodoApp());
}

class TodoApp extends StatelessWidget {
  const TodoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: themeController,
      builder: (context, _) {
        return MaterialApp(
          title: 'TaskFlow',
          debugShowCheckedModeBanner: false,
          themeMode: themeController.mode,
          theme: _buildLightTheme(),
          darkTheme: _buildDarkTheme(),
          home: const _AppGate(),
        );
      },
    );
  }
}

ThemeData _buildLightTheme() {
  const p = AppPalette.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF2563EB),
  ).copyWith(
    primary: p.accent,
    surface: p.cardBg,
    onSurface: p.textPrimary,
    surfaceContainerHighest: p.subtleSurface,
    outlineVariant: p.cardBorder,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: p.scaffold,
    useMaterial3: true,
    textTheme: GoogleFonts.plusJakartaSansTextTheme(),
    dialogTheme: DialogThemeData(
      backgroundColor: p.dialogBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: p.cardBorder),
      ),
      titleTextStyle: GoogleFonts.plusJakartaSans(
        color: p.textPrimary,
        fontSize: 22,
        fontWeight: FontWeight.w800,
      ),
      contentTextStyle: GoogleFonts.plusJakartaSans(
        color: p.textSecondary,
        fontSize: 15,
        height: 1.45,
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: p.dialogBg,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: p.accent,
      headerForegroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: p.cardBorder),
      ),
      dayOverlayColor: WidgetStatePropertyAll(
        p.accent.withValues(alpha: 0.08),
      ),
      dayForegroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.white;
        if (states.contains(WidgetState.disabled)) return p.textMuted;
        return p.textPrimary;
      }),
      dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return p.accent;
        return Colors.transparent;
      }),
      todayForegroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.white;
        return p.accent;
      }),
      todayBorder: BorderSide(color: p.accent, width: 1.4),
      yearForegroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.white;
        return p.textPrimary;
      }),
      yearBackgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return p.accent;
        return Colors.transparent;
      }),
      weekdayStyle: TextStyle(
        color: p.textSecondary,
        fontWeight: FontWeight.w600,
      ),
      headerHeadlineStyle: const TextStyle(
        color: Colors.white,
        fontSize: 28,
        fontWeight: FontWeight.w700,
      ),
      headerHelpStyle: const TextStyle(
        color: Colors.white70,
        fontWeight: FontWeight.w600,
      ),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: p.dialogBg,
      dialBackgroundColor: p.softAccentBg,
      dialHandColor: p.accent,
      dialTextColor: p.textPrimary,
      entryModeIconColor: p.accent,
      hourMinuteColor: p.softAccentBg,
      hourMinuteTextColor: p.textPrimary,
      dayPeriodColor: WidgetStateColor.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return p.accent;
        return p.softAccentBg;
      }),
      dayPeriodTextColor: WidgetStateColor.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.white;
        return p.textOnAccentSoft;
      }),
      dayPeriodBorderSide: BorderSide(color: p.accent, width: 1.2),
      helpTextStyle: TextStyle(
        color: p.textSecondary,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: p.cardBorder),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.accent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.accent,
        side: BorderSide(color: p.cardBorderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
  );
}

ThemeData _buildDarkTheme() {
  const p = AppPalette.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF2563EB),
    brightness: Brightness.dark,
  ).copyWith(
    primary: p.accent,
    surface: p.cardBg,
    onSurface: p.textPrimary,
    surfaceContainerHighest: p.subtleSurface,
    outlineVariant: p.cardBorder,
  );
  return ThemeData(
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.scaffold,
    useMaterial3: true,
    textTheme: GoogleFonts.plusJakartaSansTextTheme(ThemeData.dark().textTheme),
    dialogTheme: DialogThemeData(
      backgroundColor: p.dialogBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: p.cardBorder),
      ),
      titleTextStyle: GoogleFonts.plusJakartaSans(
        color: p.textPrimary,
        fontSize: 22,
        fontWeight: FontWeight.w800,
      ),
      contentTextStyle: GoogleFonts.plusJakartaSans(
        color: p.textSecondary,
        fontSize: 15,
        height: 1.45,
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: p.dialogBg,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: p.accent,
      headerForegroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: p.cardBorder),
      ),
      dayOverlayColor: WidgetStatePropertyAll(
        p.accent.withValues(alpha: 0.12),
      ),
      dayForegroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.white;
        if (states.contains(WidgetState.disabled)) return p.textMuted;
        return p.textPrimary;
      }),
      dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return p.accent;
        return Colors.transparent;
      }),
      todayForegroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.white;
        return p.accent;
      }),
      todayBackgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return p.accent;
        return Colors.transparent;
      }),
      todayBorder: BorderSide(color: p.accent, width: 1.4),
      yearForegroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.white;
        return p.textPrimary;
      }),
      yearBackgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return p.accent;
        return Colors.transparent;
      }),
      weekdayStyle: TextStyle(
        color: p.textSecondary,
        fontWeight: FontWeight.w600,
      ),
      headerHeadlineStyle: TextStyle(
        color: Colors.white,
        fontSize: 28,
        fontWeight: FontWeight.w700,
      ),
      headerHelpStyle: const TextStyle(
        color: Colors.white70,
        fontWeight: FontWeight.w600,
      ),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: p.dialogBg,
      dialBackgroundColor: p.softAccentBg,
      dialHandColor: p.accent,
      dialTextColor: p.textPrimary,
      entryModeIconColor: p.accent,
      hourMinuteColor: p.softAccentBg,
      hourMinuteTextColor: p.textPrimary,
      dayPeriodColor: WidgetStateColor.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return p.accent;
        return p.softAccentBg;
      }),
      dayPeriodTextColor: WidgetStateColor.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.white;
        return p.textOnAccentSoft;
      }),
      dayPeriodBorderSide: BorderSide(color: p.accent, width: 1.2),
      helpTextStyle: TextStyle(
        color: p.textSecondary,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: p.cardBorder),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.accent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.accent,
        side: BorderSide(color: p.cardBorderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
  );
}
