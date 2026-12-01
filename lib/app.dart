import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_gate.dart';
import 'services/ai_service.dart';

const brand = Color(0xFF0F766E);
const accent = Color(0xFFF97361);

class ServiceHubApp extends StatelessWidget {
  const ServiceHubApp({
    super.key,
    required this.auth,
    required this.db,
    required this.ai,
  });

  final FirebaseAuth auth;
  final FirebaseFirestore db;
  final AiService ai;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ServiceHub',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: brand,
          primary: brand,
          secondary: accent,
        ),
        scaffoldBackgroundColor: const Color(0xFFF1F7F6),
        appBarTheme: const AppBarTheme(
          backgroundColor: brand,
          foregroundColor: Colors.white,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),
      home: AuthGate(auth: auth, db: db, ai: ai),
    );
  }
}
