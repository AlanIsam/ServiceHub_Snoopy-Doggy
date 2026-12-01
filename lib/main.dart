import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
// Git-ignored: generate it with `flutterfire configure`.
import 'firebase_options.dart';
import 'services/ai_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(
    ServiceHubApp(
      auth: FirebaseAuth.instance,
      db: FirebaseFirestore.instance,
      ai: aiProxyUrl.isEmpty
          ? GeminiAiService()
          : ProxyAiService(
              url: Uri.parse(aiProxyUrl),
              auth: FirebaseAuth.instance,
            ),
    ),
  );
}
