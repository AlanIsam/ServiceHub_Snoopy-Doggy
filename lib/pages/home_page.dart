import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import 'login_page.dart';
import 'signup_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.auth});

  final FirebaseAuth auth;

  void _open(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const CircleAvatar(
                radius: 44,
                backgroundColor: brand,
                child: Icon(Icons.hub_outlined, color: Colors.white, size: 44),
              ),
              const SizedBox(height: 20),
              const Text(
                'ServiceHub',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: brand,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Your profile and services, synced to the cloud.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 40),
              FilledButton.icon(
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('New User Account'),
                onPressed: () => _open(context, SignupPage(auth: auth)),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                icon: const Icon(Icons.login),
                label: const Text('Login'),
                onPressed: () => _open(context, LoginPage(auth: auth)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
