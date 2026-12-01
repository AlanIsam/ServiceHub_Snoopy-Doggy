// Placeholder for the git-ignored lib/firebase_options.dart.
// CI copies it when the FIREBASE_OPTIONS_B64 secret is not set, so the app
// still analyzes, tests and builds. For a real run: `flutterfire configure`.
import 'package:firebase_core/firebase_core.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw UnsupportedError(
    'Firebase is not configured. Run `flutterfire configure`.',
  );
}
