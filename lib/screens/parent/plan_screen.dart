import 'package:flutter/material.dart';

import '../../models/plan.dart';
import '../../services/planner.dart';
import '../../services/store.dart';

/// Weekly lesson plan: built once a week from the previous seven days of
/// activity, because a 2-year-old's behavior varies greatly day to day.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key, required this.store});
  final Store store;

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  Future<void> _buildPlan() async {
    final s = widget.store.settings;
    final planner = WeeklyPlanner(
      activeWords: widget.store.activeWords,
      allEvents: widget.store.events,
      now: DateTime.now(),
      voiceLabels: {
        'caregiver1': s.caregiver1,
        'caregiver2': s.caregiver2,
        'guest': s.guestLabel,
        'device': 'the computer voice',
        'playful': 'the playful voice',
      },
      focusLanguage: s.focusLanguage,
    );
    await widget.store.savePlan(planner.build());
    if (mounted) setState(() {});
  }

  String _wordLabel(String id) {
    final w = widget.store.activeWords.where((w) => w.id == id).firstOrNull;
    if (w == null) return id;
    return '${w.emoji} ${w.en} · ${w.ro} · ${w.esFor(widget.store.settings.spanishVariantKey)}';
  }

  String _langName(String code) => switch (code) {
        'ro' => 'Romanian',
        'es' => 'Spanish',
        _ => 'English',
      };

  @override
  Widget build(BuildContext context) {
    final plan = widget.store.currentPlan;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Weekly lesson plan',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                const Text(
                  'Built from the last seven days of play. Words your child heard '
                  'but did not try come first, then words not heard for four or '
                  'more days, then at most two new words per day.',
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _buildPlan,
                  icon: const Icon(Icons.auto_awesome),
                  label: Text(plan == null
                      ? 'Build this week\'s plan'
                      : 'Rebuild plan from the last 7 days'),
                ),
              ],
            ),
          ),
        ),
        if (plan == null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'No plan yet. Let your child play for a few days, then build the '
              'first weekly plan. Until then, sessions use gentle defaults of '
              'the most familiar words.',
              textAlign: TextAlign.center,
            ),
          )
        else ...[
          _section('Engagement', [
            Text(plan.engagementSentence,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
          if (plan.voiceSentence.isNotEmpty)
            _section('Voice comparison', [
              Text(plan.voiceSentence),
              const SizedBox(height: 8),
              for (final v in plan.voiceStats)
                _bullet(
                    '${widget.store.settings.voiceLabel(v.source)}: responded to '
                    '${v.responses} of ${v.invitations} invitations'),
            ]),
          if (plan.notes.isNotEmpty)
            _section('Things worth knowing',
                [for (final n in plan.notes) _bullet(n)]),
          if (plan.replacements.isNotEmpty)
            _section('Words temporarily replaced', [
              for (final r in plan.replacements)
                _bullet(
                    '${_wordLabel(r.replacedWordId)} → ${_wordLabel(r.replacementWordId)}\n${r.reason}'),
            ]),
          _section('Tonight at dinner — four words to drop in naturally', [
            for (final d in plan.dinnerWords) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_wordLabel(d.wordId),
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text('Say it in ${_langName(d.language)} ${d.moment}.'),
                    Text('If there\'s no response: ${d.ifNoResponse}',
                        style: TextStyle(color: Colors.grey.shade700)),
                  ],
                ),
              ),
            ],
          ]),
          _section('Day by day', [
            for (final day in plan.days) _dayTile(day),
          ]),
          _section('Summary of changes', [
            if (plan.addedWordIds.isNotEmpty)
              _bullet(
                  'New this week (max two per day): ${plan.addedWordIds.map(_wordLabel).join(';  ')}'),
            if (plan.addedWordIds.isEmpty)
              _bullet(plan.laggingLanguage != null
                  ? 'No new words this week — ${_langName(plan.laggingLanguage!)} needs a gentler pace, so we are repeating familiar words instead.'
                  : 'No new words this week.'),
            _bullet(
                'Repeated familiar words: ${plan.repeatedWordIds.take(8).map(_wordLabel).join(';  ')}'),
          ]),
        ],
        const SizedBox(height: 16),
        Card(
          color: Colors.amber.shade50,
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'A gentle reminder: this app supports your conversations and play — '
              'it does not replace them, and it does not measure or diagnose '
              'anything about your child\'s development. Normal toddler '
              'pronunciation is never a failure. If you ever have questions '
              'about speech development, a paediatrician or speech-language '
              'professional is the right person to ask.',
            ),
          ),
        ),
      ],
    );
  }

  Widget _dayTile(DayPlan day) {
    return ExpansionTile(
      title: Text(day.dateIso),
      subtitle: Text(day.newWordIds.isEmpty
          ? 'Familiar words only'
          : 'New: ${day.newWordIds.map(_wordLabel).join(',  ')}'),
      children: [
        for (var i = 0; i < day.activities.length; i++)
          ListTile(
            title: Text('Activity ${i + 1} (under two minutes)'),
            subtitle: Text([
              for (final id in day.activities[i].wordIds) _wordLabel(id)
            ].join('\n')),
          ),
      ],
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _bullet(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('•  '),
            Expanded(child: Text(text)),
          ],
        ),
      );
}
