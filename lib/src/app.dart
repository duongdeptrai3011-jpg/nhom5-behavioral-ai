import 'package:flutter/material.dart';
import 'services/api_service.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';

// Luxury Matte Charcoal Studio Palette (BMW iX editorial aesthetic)
const ink = Color(0xFF141618);
const panel = Color(0xFF222427);
const panel2 = Color(0xFF2B2E32);
const cyan = Color(0xFF35D6B0);
const muted = Color(0xFF9EA4AC);

class BehavioralAnalyzerApp extends StatelessWidget {
  const BehavioralAnalyzerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Behavioral AI · Nhóm 05',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: ink,
        colorScheme: const ColorScheme.dark(
          primary: Colors.white,
          secondary: cyan,
          surface: panel,
        ),
        useMaterial3: true,
        cardTheme: CardThemeData(
          color: panel,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color(0xFF313438), width: 1),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: panel2,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      home: ApiService.isLoggedIn ? const HomeScreen() : const AuthScreen(),
    );
  }
}
