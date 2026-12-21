import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'features/auth/screens/auth_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Load your secret .env file first
  await dotenv.load(fileName: '.env');

  // 2. Initialize Supabase (keep your existing URL and publishableKey!)
  await Supabase.initialize(
    url: 'https://duzrisyewzjloeidvtsx.supabase.co',
    publishableKey: 'sb_publishable_7d0sX0R98l9uGoSN3bMFrA_sey1vh22',
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fitness System',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.blue, useMaterial3: true),
      home: const AuthGate(),
    );
  }
}
