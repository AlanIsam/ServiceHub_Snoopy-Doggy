import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'pages/home_page.dart';
import 'pages/service_page.dart';

/// Signed in -> ServicePage, signed out -> HomePage.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key, required this.auth, required this.db});

  final FirebaseAuth auth;
  final FirebaseFirestore db;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: auth.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return snapshot.hasData
            ? ServicePage(auth: auth, db: db)
            : HomePage(auth: auth);
      },
    );
  }
}
