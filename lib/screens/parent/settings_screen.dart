import 'package:flutter/material.dart';

import '../../models/settings.dart';
import '../../services/store.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.store, required this.onChanged});
  final Store store;
  final VoidCallback onChanged;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Store get store => widget.store;
  AppSettings get s => store.settings;

  Future<void> _save() async {
    await store.saveSettings();
    widget.onChanged();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Voices & languages', style: Theme.of(context).textTheme.titleMedium),
        ListTile(
          title: const Text('Regional Spanish'),
          subtitle: Text(spanishVariantLabels[s.spanishVariant]!),
          trailing: DropdownButton<SpanishVariant>(
            value: s.spanishVariant,
            onChanged: (v) {
              if (v != null) {
                s.spanishVariant = v;
                _save();
              }
            },
            items: [
              for (final v in SpanishVariant.values)
                DropdownMenuItem(value: v, child: Text(v.name)),
            ],
          ),
        ),
        ListTile(
          title: const Text('Voices'),
          subtitle: const Text('Family recordings, device voices, or both (family preferred)'),
          trailing: DropdownButton<VoiceMode>(
            value: s.voiceMode,
            onChanged: (v) {
              if (v != null) {
                s.voiceMode = v;
                _save();
              }
            },
            items: const [
              DropdownMenuItem(value: VoiceMode.family, child: Text('Family')),
              DropdownMenuItem(value: VoiceMode.device, child: Text('Device')),
              DropdownMenuItem(value: VoiceMode.both, child: Text('Both')),
            ],
          ),
        ),
        SwitchListTile(
          title: const Text('Rotate language order between sessions'),
          subtitle: const Text('Off = always English, Romanian, Spanish'),
          value: s.orderMode == LanguageOrderMode.rotate,
          onChanged: (v) {
            s.orderMode = v ? LanguageOrderMode.rotate : LanguageOrderMode.fixed;
            _save();
          },
        ),
        ListTile(
          title: const Text('Language to encourage'),
          subtitle: const Text(
              'All three languages still play on every tap; the "Can you say…?" invitations come in this language more often.'),
          trailing: DropdownButton<String>(
            value: s.focusLanguage ?? 'balanced',
            onChanged: (v) {
              s.focusLanguage = v == 'balanced' ? null : v;
              _save();
            },
            items: const [
              DropdownMenuItem(value: 'balanced', child: Text('Balanced')),
              DropdownMenuItem(value: 'en', child: Text('English')),
              DropdownMenuItem(value: 'ro', child: Text('Romanian')),
              DropdownMenuItem(value: 'es', child: Text('Spanish')),
            ],
          ),
        ),
        _nameField('What your child calls caregiver 1 (the "Mommy" picture)',
            s.caregiver1, (v) {
          s.caregiver1 = v;
          _save();
        }),
        _nameField('What your child calls caregiver 2 (the "Daddy" picture)',
            s.caregiver2, (v) {
          s.caregiver2 = v;
          _save();
        }),
        const Divider(height: 32),
        Text('Volumes', style: Theme.of(context).textTheme.titleMedium),
        _volume('Speech', s.speechVolume, (v) {
          s.speechVolume = v;
          _save();
        }),
        _volume('Praise', s.praiseVolume, (v) {
          s.praiseVolume = v;
          _save();
        }),
        _volume('Sound effects', s.effectsVolume, (v) {
          s.effectsVolume = v;
          _save();
        }),
        const Divider(height: 32),
        Text('Voices', style: Theme.of(context).textTheme.titleMedium),
        SwitchListTile(
          title: const Text('Playful voice'),
          subtitle: const Text(
              'A higher-pitched, sing-songy version of the device voice — the warm toddler-presenter style — used whenever the computer speaks.'),
          value: s.playfulDeviceVoice,
          onChanged: (v) {
            s.playfulDeviceVoice = v;
            _save();
          },
        ),
        SwitchListTile(
          title: const Text('Compare voices'),
          subtitle: const Text(
              'Rotates which voice leads each session (your recordings, the guest voice, the computer voice, the playful voice) and reports in the weekly plan which voice your child responds to most. Your child never notices — every session looks the same.'),
          value: s.voiceExperimentEnabled,
          onChanged: (v) {
            s.voiceExperimentEnabled = v;
            _save();
          },
        ),
        _nameField(
            'Guest voice name (any voice you have the right to use, e.g. Grandma)',
            s.guestLabel, (v) {
          s.guestLabel = v;
          _save();
        }),
        const Divider(height: 32),
        SwitchListTile(
          title: const Text('Pause microphone'),
          subtitle: const Text(
              'When paused, the app never listens. Repetition invitations still happen; your child is praised for listening.'),
          secondary: Icon(s.micPaused ? Icons.mic_off : Icons.mic,
              color: s.micPaused ? Colors.red : null),
          value: s.micPaused,
          onChanged: (v) {
            s.micPaused = v;
            _save();
          },
        ),
        const SizedBox(height: 16),
        Card(
          color: Colors.amber.shade50,
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'About this app\n\n'
              '• No advertisements, external links, or in-app purchases.\n'
              '• No account, no cloud: recordings, photos, and history stay on this device.\n'
              '• The microphone is used only to notice that your child vocalized, '
              'never to judge pronunciation, and captures are deleted immediately.\n'
              '• This is a play tool that supports your interaction with your child. '
              'It is not a substitute for conversation, play, or professional advice, '
              'and it makes no claims about speech or development.',
            ),
          ),
        ),
      ],
    );
  }

  Widget _nameField(String label, String value, ValueChanged<String> onDone) {
    final controller = TextEditingController(text: value);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        onSubmitted: onDone,
        onTapOutside: (_) => onDone(controller.text.trim().isEmpty ? value : controller.text.trim()),
      ),
    );
  }

  Widget _volume(String label, double value, ValueChanged<double> onChanged) {
    return Row(
      children: [
        SizedBox(width: 110, child: Text(label)),
        Expanded(
          child: Slider(value: value, onChanged: onChanged),
        ),
      ],
    );
  }
}
