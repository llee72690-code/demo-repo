import 'package:flutter/material.dart';

import '../../services/store.dart';
import 'history_screen.dart';
import 'plan_screen.dart';
import 'settings_screen.dart';
import 'words_screen.dart';

/// The parent-only area. The child never reaches this without passing the
/// hold-to-open corner button and the math gate.
class ParentHomeScreen extends StatefulWidget {
  const ParentHomeScreen({super.key, required this.store});
  final Store store;

  @override
  State<ParentHomeScreen> createState() => _ParentHomeScreenState();
}

class _ParentHomeScreenState extends State<ParentHomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final pages = [
      PlanScreen(store: store),
      WordsScreen(store: store),
      HistoryScreen(store: store),
      SettingsScreen(store: store, onChanged: () => setState(() {})),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Parent area'),
        actions: [
          // Prominent microphone pause — always visible, one tap.
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                Icon(
                  store.settings.micPaused ? Icons.mic_off : Icons.mic,
                  color: store.settings.micPaused ? Colors.red : null,
                ),
                Switch(
                  value: !store.settings.micPaused,
                  onChanged: (v) async {
                    setState(() => store.settings.micPaused = !v);
                    await store.saveSettings();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (store.settings.micPaused)
            Container(
              width: double.infinity,
              color: Colors.red.shade50,
              padding: const EdgeInsets.all(8),
              child: const Text(
                'Microphone is paused. The app will not listen for repetitions until you turn it back on.',
                textAlign: TextAlign.center,
              ),
            ),
          Expanded(child: pages[_tab]),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.calendar_month), label: 'This week'),
          NavigationDestination(icon: Icon(Icons.image), label: 'Words'),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}
