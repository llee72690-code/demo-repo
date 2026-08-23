import 'package:flutter/material.dart';

import 'screens/child/child_home.dart';
import 'screens/setup/setup_wizard.dart';
import 'services/store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await Store.load();
  runApp(TinyTalkerApp(store: store));
}

class TinyTalkerApp extends StatelessWidget {
  const TinyTalkerApp({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tiny Talker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFFB74D)),
        useMaterial3: true,
      ),
      home: store.settings.setupComplete
          ? ChildHomeScreen(store: store)
          : SetupWizard(store: store),
    );
  }
}
