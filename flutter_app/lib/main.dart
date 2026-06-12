import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'providers/accessibility_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/splash_screen.dart';

void main() async {
  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      runApp(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (context) => ThemeProvider()),
            ChangeNotifierProvider(
              create: (context) => AccessibilityProvider(),
            ),
          ],
          child: const MyApp(),
        ),
      );
    },
    (error, stack) {
      // handle error silently in production
      debugPrint("Uncaught error: $error");
    },
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer2<ThemeProvider, AccessibilityProvider>(
      builder: (context, themeProvider, accessibility, child) {
        final textTheme = GoogleFonts.cairoTextTheme().apply(
          bodyColor: const Color(0xFF1F2937),
          displayColor: const Color(0xFF1F2937),
        );
        final highContrastLight = accessibility.highContrastEnabled;
        final controlScale = accessibility.controlScaleFactor;
        final lightPrimary = highContrastLight
            ? Colors.black
            : const Color(0xFF0F3C66);
        final lightSecondary = highContrastLight
            ? const Color(0xFFFFC107)
            : const Color(0xFF1D4ED8);
        final lightSurface = highContrastLight ? Colors.white : Colors.white;
        final lightBackground = highContrastLight
            ? Colors.white
            : const Color(0xFFF8FAFC);
        final lightOnSurface = highContrastLight
            ? Colors.black
            : const Color(0xFF1D1D1D);

        final darkPrimary = accessibility.highContrastEnabled
            ? const Color(0xFFFFEB3B)
            : const Color(0xFF3B82F6);
        final darkSecondary = accessibility.highContrastEnabled
            ? Colors.white
            : const Color(0xFF60A5FA);

        return MaterialApp(
          title: 'EduPorta',
          debugShowCheckedModeBanner: false,
          themeMode: themeProvider.themeMode,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: lightPrimary,
              primary: lightPrimary,
              secondary: lightSecondary,
              surface: lightSurface,
              surfaceContainerHighest: highContrastLight
                  ? const Color(0xFFF3F4F6)
                  : const Color(0xFFF1F5F9),
              onSurfaceVariant: highContrastLight
                  ? Colors.black87
                  : const Color(0xFF64748B),
              brightness: Brightness.light,
            ),
            scaffoldBackgroundColor: lightBackground,
            textTheme: textTheme,
            appBarTheme: AppBarTheme(
              backgroundColor: lightSurface,
              foregroundColor: lightOnSurface,
              elevation: 0,
              centerTitle: true,
              titleTextStyle: GoogleFonts.cairo(
                color: lightOnSurface,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            cardTheme: CardThemeData(
              color: Colors.white,
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                minimumSize: Size(0, 48 * controlScale),
                padding: EdgeInsets.symmetric(
                  horizontal: 16 * controlScale,
                  vertical: 12 * controlScale,
                ),
              ),
            ),
            outlinedButtonTheme: OutlinedButtonThemeData(
              style: OutlinedButton.styleFrom(
                minimumSize: Size(0, 48 * controlScale),
                padding: EdgeInsets.symmetric(
                  horizontal: 16 * controlScale,
                  vertical: 12 * controlScale,
                ),
              ),
            ),
            iconButtonTheme: IconButtonThemeData(
              style: IconButton.styleFrom(
                minimumSize: Size(44 * controlScale, 44 * controlScale),
              ),
            ),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: lightSurface,
              labelStyle: GoogleFonts.cairo(
                color: highContrastLight
                    ? Colors.black87
                    : const Color(0xFF64748B),
              ),
              hintStyle: GoogleFonts.cairo(
                color: highContrastLight
                    ? Colors.black54
                    : const Color(0xFF94A3B8),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: highContrastLight
                      ? Colors.black
                      : const Color(0xFFE2E8F0),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: highContrastLight
                      ? Colors.black
                      : const Color(0xFFE2E8F0),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: lightPrimary),
              ),
            ),
            dialogTheme: DialogThemeData(
              backgroundColor: lightSurface,
              titleTextStyle: GoogleFonts.cairo(
                color: lightOnSurface,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
              contentTextStyle: GoogleFonts.cairo(color: lightOnSurface),
            ),
            bottomSheetTheme: const BottomSheetThemeData(
              backgroundColor: Colors.white,
              modalBackgroundColor: Colors.white,
            ),
            dropdownMenuTheme: DropdownMenuThemeData(
              textStyle: GoogleFonts.cairo(color: lightOnSurface),
            ),
            dividerTheme: DividerThemeData(
              color: highContrastLight
                  ? Colors.black26
                  : const Color(0xFFE2E8F0),
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF0F3C66),
              primary: darkPrimary,
              secondary: darkSecondary,
              surface: accessibility.highContrastEnabled
                  ? Colors.black
                  : const Color(0xFF1E293B),
              surfaceContainerHighest: accessibility.highContrastEnabled
                  ? const Color(0xFF111827)
                  : const Color(0xFF334155),
              onSurface: Colors.white,
              onSurfaceVariant: accessibility.highContrastEnabled
                  ? Colors.white
                  : const Color(0xFFCBD5E1),
              brightness: Brightness.dark,
            ),
            scaffoldBackgroundColor: accessibility.highContrastEnabled
                ? Colors.black
                : const Color(0xFF0F172A),
            textTheme: GoogleFonts.cairoTextTheme(
              ThemeData.dark().textTheme,
            ).apply(bodyColor: Colors.white, displayColor: Colors.white),
            appBarTheme: AppBarTheme(
              backgroundColor: const Color(0xFF1E293B),
              foregroundColor: Colors.white,
              elevation: 0,
              centerTitle: true,
              titleTextStyle: GoogleFonts.cairo(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            cardTheme: CardThemeData(
              color: const Color(0xFF1E293B),
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                minimumSize: Size(0, 48 * controlScale),
                padding: EdgeInsets.symmetric(
                  horizontal: 16 * controlScale,
                  vertical: 12 * controlScale,
                ),
              ),
            ),
            outlinedButtonTheme: OutlinedButtonThemeData(
              style: OutlinedButton.styleFrom(
                minimumSize: Size(0, 48 * controlScale),
                padding: EdgeInsets.symmetric(
                  horizontal: 16 * controlScale,
                  vertical: 12 * controlScale,
                ),
              ),
            ),
            iconButtonTheme: IconButtonThemeData(
              style: IconButton.styleFrom(
                minimumSize: Size(44 * controlScale, 44 * controlScale),
              ),
            ),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: const Color(0xFF1E293B),
              labelStyle: GoogleFonts.cairo(color: const Color(0xFFCBD5E1)),
              hintStyle: GoogleFonts.cairo(color: const Color(0xFF94A3B8)),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF334155)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF334155)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF60A5FA)),
              ),
            ),
            dialogTheme: DialogThemeData(
              backgroundColor: const Color(0xFF1E293B),
              titleTextStyle: GoogleFonts.cairo(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
              contentTextStyle: GoogleFonts.cairo(
                color: const Color(0xFFCBD5E1),
              ),
            ),
            bottomSheetTheme: const BottomSheetThemeData(
              backgroundColor: Color(0xFF1E293B),
              modalBackgroundColor: Color(0xFF1E293B),
            ),
            dropdownMenuTheme: DropdownMenuThemeData(
              textStyle: GoogleFonts.cairo(color: Colors.white),
            ),
            dividerTheme: const DividerThemeData(color: Color(0xFF334155)),
          ),
          builder: (context, child) {
            if (child == null) return const SizedBox.shrink();
            return Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(accessibility.textScaleFactor),
                ),
                child: child,
              ),
            );
          },
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('ar', '')],
          locale: const Locale('ar', ''),
          home: const SplashScreen(),
        );
      },
    );
  }
}
