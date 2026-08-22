import 'package:flutter/material.dart';

import '../../data/starter_words.dart';
import '../../models/settings.dart';
import '../../services/store.dart';
import '../child/child_home.dart';

/// One-time parent setup. Asks only what the specification requires:
/// regional Spanish, caregiver names, voice preference, language order,
/// and which starter words are not relevant at home.
class SetupWizard extends StatefulWidget {
  const SetupWizard({super.key, required this.store});
  final Store store;

  @override
  State<SetupWizard> createState() => _SetupWizardState();
}

class _SetupWizardState extends State<SetupWizard> {
  final _pageController = PageController();
  int _page = 0;

  SpanishVariant _variant = SpanishVariant.spain;
  final _name1 = TextEditingController(text: 'Mama');
  final _name2 = TextEditingController(text: 'Dada');
  VoiceMode _voiceMode = VoiceMode.both;
  LanguageOrderMode _orderMode = LanguageOrderMode.fixed;
  String? _focusLanguage;
  final Set<String> _notRelevant = {};

  static const _pageCount = 7;

  Future<void> _finish() async {
    final s = widget.store.settings;
    s.spanishVariant = _variant;
    s.caregiver1 = _name1.text.trim().isEmpty ? 'Mama' : _name1.text.trim();
    s.caregiver2 = _name2.text.trim().isEmpty ? 'Dada' : _name2.text.trim();
    s.voiceMode = _voiceMode;
    s.orderMode = _orderMode;
    s.focusLanguage = _focusLanguage;

    // Start from the automatic 30 starter words; swap out anything the
    // family marked as not relevant, refilling from the catalog so the
    // child still starts with a full set.
    final active = starterWords.map((w) => w.id).toList();
    final replacementPool = catalogWords.map((w) => w.id).toList();
    var poolIdx = 0;
    for (var i = 0; i < active.length; i++) {
      if (_notRelevant.contains(active[i]) && poolIdx < replacementPool.length) {
        active[i] = replacementPool[poolIdx++];
      }
    }
    s.activeWordIds = active;
    s.setupComplete = true;
    await widget.store.saveSettings();

    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) => ChildHomeScreen(store: widget.store),
    ));
  }

  void _next() {
    if (_page == _pageCount - 1) {
      _finish();
    } else {
      _pageController.nextPage(
          duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Setup for grown-ups (${_page + 1}/$_pageCount)')),
      body: PageView(
        controller: _pageController,
        physics: const NeverScrollableScrollPhysics(),
        onPageChanged: (i) => setState(() => _page = i),
        children: [
          _intro(),
          _spanishPage(),
          _namesPage(),
          _voicesPage(),
          _orderPage(),
          _focusPage(),
          _wordsPage(),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              if (_page > 0)
                TextButton(
                  onPressed: () => _pageController.previousPage(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut),
                  child: const Text('Back'),
                ),
              const Spacer(),
              FilledButton(
                onPressed: _next,
                child: Text(_page == _pageCount - 1 ? 'Start playing' : 'Next'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _wrap(String title, List<Widget> children) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          ...children,
        ],
      );

  Widget _intro() => _wrap('Welcome!', [
        const Text(
          'Tiny Talker is a voice-first word game for your 2-year-old in '
          'English, Romanian and Spanish. Your child taps big pictures and '
          'hears the words; you get a private weekly plan.\n\n'
          'A few quick questions so the app fits your home. Everything can '
          'be changed later in the parent area.\n\n'
          'This app supports your conversations and play — it never replaces '
          'them, and it makes no claims about your child\'s development.',
        ),
      ]);

  Widget _spanishPage() => _wrap('Which Spanish does your family use?', [
        for (final v in SpanishVariant.values)
          RadioListTile<SpanishVariant>(
            title: Text(spanishVariantLabels[v]!),
            value: v,
            groupValue: _variant,
            onChanged: (x) => setState(() => _variant = x!),
          ),
        const SizedBox(height: 8),
        const Text(
            'Words that differ by region — like carro, coche or auto — will use your choice consistently.'),
      ]);

  Widget _namesPage() => _wrap('What does your child call you?', [
        const Text('These names are used for the two "people" pictures, spoken exactly as your child knows them.'),
        const SizedBox(height: 16),
        TextField(
          controller: _name1,
          decoration: const InputDecoration(
              labelText: 'Caregiver 1 (e.g. Mama, Mami, Mommy)',
              border: OutlineInputBorder()),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _name2,
          decoration: const InputDecoration(
              labelText: 'Caregiver 2 (e.g. Dada, Tati, Papi)',
              border: OutlineInputBorder()),
        ),
      ]);

  Widget _voicesPage() => _wrap('Whose voices should your child hear?', [
        RadioListTile<VoiceMode>(
          title: const Text('Family recordings only'),
          subtitle: const Text('You record each word in the parent area; unrecorded words stay silent until recorded'),
          value: VoiceMode.family,
          groupValue: _voiceMode,
          onChanged: (v) => setState(() => _voiceMode = v!),
        ),
        RadioListTile<VoiceMode>(
          title: const Text('Device voices only'),
          subtitle: const Text('Natural speech synthesis, works immediately'),
          value: VoiceMode.device,
          groupValue: _voiceMode,
          onChanged: (v) => setState(() => _voiceMode = v!),
        ),
        RadioListTile<VoiceMode>(
          title: const Text('Both (recommended)'),
          subtitle: const Text('Your recordings where they exist, device voices for the rest'),
          value: VoiceMode.both,
          groupValue: _voiceMode,
          onChanged: (v) => setState(() => _voiceMode = v!),
        ),
      ]);

  Widget _orderPage() => _wrap('Language order', [
        RadioListTile<LanguageOrderMode>(
          title: const Text('Always the same order'),
          subtitle: const Text('English, then Romanian, then Spanish — predictable and calming'),
          value: LanguageOrderMode.fixed,
          groupValue: _orderMode,
          onChanged: (v) => setState(() => _orderMode = v!),
        ),
        RadioListTile<LanguageOrderMode>(
          title: const Text('Rotate between sessions'),
          subtitle: const Text('A different language leads each session'),
          value: LanguageOrderMode.rotate,
          groupValue: _orderMode,
          onChanged: (v) => setState(() => _orderMode = v!),
        ),
      ]);

  Widget _focusPage() => _wrap('A language to encourage?', [
        const Text(
            'Every tap always plays all three languages. If your child understands '
            'one language well but prefers answering in another, choose it here: '
            'the gentle "Can you say…?" invitations will come in that language '
            'more often. You can change this anytime.'),
        const SizedBox(height: 8),
        RadioListTile<String?>(
          title: const Text('Balanced — no preference'),
          value: null,
          groupValue: _focusLanguage,
          onChanged: (v) => setState(() => _focusLanguage = v),
        ),
        for (final (code, label) in [
          ('en', 'English'),
          ('ro', 'Romanian'),
          ('es', 'Spanish')
        ])
          RadioListTile<String?>(
            title: Text(label),
            value: code,
            groupValue: _focusLanguage,
            onChanged: (v) => setState(() => _focusLanguage = v),
          ),
      ]);

  Widget _wordsPage() => _wrap('Any words that don\'t fit your home?', [
        const Text(
            'The app starts with 30 familiar objects and people. Untick anything your child rarely sees — it will be swapped for another familiar home word. You can fine-tune every word later.'),
        const SizedBox(height: 8),
        for (final w in starterWords)
          CheckboxListTile(
            title: Text('${w.emoji}  ${w.en} · ${w.ro} · ${w.esFor(_variant.name)}'),
            value: !_notRelevant.contains(w.id),
            onChanged: (checked) => setState(() {
              if (checked == false) {
                _notRelevant.add(w.id);
              } else {
                _notRelevant.remove(w.id);
              }
            }),
          ),
      ]);
}
