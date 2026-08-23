import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/store.dart';

/// Private activity history. Stored only on this device; parents can
/// export it as a file or delete it entirely.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.store});
  final Store store;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  Store get store => widget.store;

  Future<void> _export() async {
    final path = await store.exportHistory();
    await SharePlus.instance.share(
      ShareParams(files: [XFile(path)], subject: 'Tiny Talker activity history'),
    );
  }

  Future<void> _deleteAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete all history?'),
        content: const Text(
            'This permanently erases every activity record on this device. Weekly plans already built are kept.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await store.deleteHistory();
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final events = store.events;
    final words = store.activeWords;

    // Aggregate per word.
    final taps = <String, int>{};
    final attempts = <String, int>{};
    final noResponse = <String, int>{};
    final timeMs = <String, int>{};
    final lastSeen = <String, DateTime>{};
    for (final e in events) {
      final id = e.wordId;
      if (id == null) continue;
      if (e.type == 'tap') {
        taps[id] = (taps[id] ?? 0) + 1;
        timeMs[id] = (timeMs[id] ?? 0) + (e.durationMs ?? 0);
        final t = e.time;
        if (lastSeen[id] == null || t.isAfter(lastSeen[id]!)) lastSeen[id] = t;
      } else if (e.type == 'attempt') {
        if (e.quality == 'none') {
          noResponse[id] = (noResponse[id] ?? 0) + 1;
        } else {
          attempts[id] = (attempts[id] ?? 0) + 1;
        }
      }
    }
    final totalSeconds = events
            .where((e) => e.type == 'session_end')
            .fold<int>(0, (sum, e) => sum + (e.durationMs ?? 0)) ~/
        1000;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Private activity history',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text('Total play time: ${totalSeconds ~/ 60} min ${totalSeconds % 60} s '
                    '· ${events.where((e) => e.type == "session_end").length} sessions'),
                const SizedBox(height: 4),
                const Text(
                  'Stored only on this device. "Attempt detected" means your '
                  'child vocalized — approximate toddler pronunciation always '
                  'counts. "No response" is simply information, never a failure.',
                ),
                const SizedBox(height: 12),
                Wrap(spacing: 8, children: [
                  if (!kIsWeb)
                    OutlinedButton.icon(
                        onPressed: _export,
                        icon: const Icon(Icons.ios_share),
                        label: const Text('Export')),
                  OutlinedButton.icon(
                      onPressed: _deleteAll,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete all')),
                ]),
              ],
            ),
          ),
        ),
        for (final w in words)
          if ((taps[w.id] ?? 0) > 0)
            ListTile(
              leading: Text(w.emoji, style: const TextStyle(fontSize: 28)),
              title: Text(w.en),
              subtitle: Text(
                'Tapped ${taps[w.id]}× · attempts: ${attempts[w.id] ?? 0} '
                '· no response: ${noResponse[w.id] ?? 0} '
                '· time: ${((timeMs[w.id] ?? 0) / 1000).round()} s'
                '${lastSeen[w.id] != null ? ' · last heard ${_ago(lastSeen[w.id]!)}' : ''}',
              ),
            ),
        if (events.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('No activity yet — hand the device to your little one!',
                textAlign: TextAlign.center),
          ),
      ],
    );
  }

  String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inDays > 0) return '${d.inDays} day(s) ago';
    if (d.inHours > 0) return '${d.inHours} hour(s) ago';
    return 'today';
  }
}
