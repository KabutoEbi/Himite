import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

import 'firebase_options.dart';
import 'repositories/cloud_repository.dart';
import 'screens/auth_gate.dart';
import 'theme/app_theme.dart';
import 'utils/app_messenger.dart';
import 'utils/firebase_runtime.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final options = DefaultFirebaseOptions.currentPlatform;
  await Firebase.initializeApp(
    options: const bool.fromEnvironment('USE_FIREBASE_EMULATORS')
        ? FirebaseOptions(
            apiKey: options.apiKey,
            appId: options.appId,
            messagingSenderId: options.messagingSenderId,
            projectId: 'demo-himite',
          )
        : options,
  );
  await initializeFirebaseRuntime();
  if (const bool.fromEnvironment('USE_FIREBASE_EMULATORS')) {
    const host = String.fromEnvironment(
      'EMULATOR_HOST',
      defaultValue: 'localhost',
    );
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
    CloudRepository().functions.useFunctionsEmulator(host, 5001);
  }
  await Hive.initFlutter();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      scaffoldMessengerKey: appScaffoldMessengerKey,
      title: 'Himite',
      theme: createAppTheme(),
      home: const AuthGate(),
    );
  }
}
