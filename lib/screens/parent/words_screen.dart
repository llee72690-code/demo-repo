import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';

import '../../data/starter_words.dart';
import '../../models/word.dart';
import '../../services/store.dart';

/// Parent word manager: see all 30 words with their translations, swap any
/// word for a more relevant one, add custom home words, attach family
/// photos, and record family voices per word and language.
class WordsScreen extends StatefulWidget {
  const WordsScreen({super.key, required this.store});
  final Store store;

  @override
  State<WordsScreen> createState() => _WordsScreenState();
}

class _WordsScreenState extends State<WordsScreen> {
  final _picker = ImagePicker();

  Store get store => widget.store;

  @override
  Widget build(BuildContext context) {
    final words = store.activeWords;
    final variant = store.settings.spanishVariantKey;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          color: Colors.blue.shade50,
          child: const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'These are the 30 words currently in play, chosen automatically '
              'from familiar toddler objects. Tap a word to replace it, add a '
              'family photo, or record your own voices. Translations are '
              'standard forms — please have a fluent Romanian and Spanish '
              'speaker glance over them, and correct anything via '
              '"replace with my own word".',
            ),
          ),
        ),
        for (final w in words)
          Card(
            child: ListTile(
              leading: _thumb(w),
              title: Text('${w.en}  ·  ${w.ro}  ·  ${w.esFor(variant)}'),
              subtitle: Text(_recordingSummary(w)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openWord(w),
            ),
          ),
      ],
    );
  }

  Widget _thumb(WordEntry w) {
    final photo = store.photoFor(w.id);
    if (photo != null && File(photo).existsSync()) {
      return CircleAvatar(backgroundImage: FileImage(File(photo)));
    }
    return CircleAvatar(
      backgroundColor: Colors.orange.shade50,
      child: Text(w.emoji, style: const TextStyle(fontSize: 20)),
    );
  }

  String _recordingSummary(WordEntry w) {
    final langs = ['en', 'ro', 'es']
        .where((l) => store.hasAnyRecording(w.id, l))
        .map((l) => l.toUpperCase())
        .toList();
    final photo = store.photoFor(w.id) != null ? 'family photo' : 'built-in picture';
    return langs.isEmpty
        ? '$photo · device voice'
        : '$photo · family voice: ${langs.join(", ")}';
  }

  void _openWord(WordEntry w) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _WordSheet(
        store: store,
        word: w,
        picker: _picker,
        onChanged: () => setState(() {}),
      ),
    );
  }
}

class _WordSheet extends StatefulWidget {
  const _WordSheet({
    required this.store,
    required this.word,
    required this.picker,
    required this.onChanged,
  });

  final Store store;
  final WordEntry word;
  final ImagePicker picker;
  final VoidCallback onChanged;

  @override
  State<_WordSheet> createState() => _WordSheetState();
}

class _WordSheetState extends State<_WordSheet> {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  String? _recordingLang;
  String _profile = 'caregiver1';
  AudioEncoder _webEncoder = AudioEncoder.opus;

  Store get store => widget.store;
  WordEntry get word => widget.word;

  @override
  void dispose() {
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggleRecording(String lang) async {
    if (_recordingLang == lang) {
      final url = await _recorder.stop();
      // In a browser the recorder hands back a temporary blob; persist it
      // into the browser's local storage so it survives reloads.
      if (kIsWeb && url != null) {
        final resp = await http.get(Uri.parse(url));
        final bytes = resp.bodyBytes;
        if (bytes.isEmpty) {
          setState(() => _recordingLang = null);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text(
                    'The recording captured no sound — please try again.')));
          }
          return;
        }
        final headerMime = resp.headers['content-type'];
        final fallback = (headerMime != null && headerMime.startsWith('audio/'))
            ? headerMime
            : (_webEncoder == AudioEncoder.aacLc ? 'audio/mp4' : 'audio/webm');
        await store.saveRecordingBytes(word.id, lang,
            profile: _profile, bytes: bytes, mime: fallback);
      }
      setState(() => _recordingLang = null);
      widget.onChanged();
      return;
    }
    if (!await _recorder.hasPermission()) return;
    if (kIsWeb) {
      // Prefer AAC/MP4: every browser can PLAY it. (iPhones can record
      // WebM but cannot play it back — recording would be unhearable.)
      _webEncoder = AudioEncoder.aacLc;
      if (!await _recorder.isEncoderSupported(_webEncoder)) {
        _webEncoder = AudioEncoder.opus; // older Chrome/Firefox
      }
      await _recorder.start(RecordConfig(encoder: _webEncoder), path: '');
    } else {
      await _recorder.start(const RecordConfig(),
          path: store.recordingPath(word.id, lang, profile: _profile));
    }
    setState(() => _recordingLang = lang);
  }

  Future<void> _play(String lang) async {
    try {
      if (kIsWeb) {
        final url = store.recordingDataUrl(word.id, lang, profile: _profile);
        if (url != null) await _player.play(UrlSource(url));
        return;
      }
      await _player.play(DeviceFileSource(
          store.recordingPath(word.id, lang, profile: _profile)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'This recording could not be played — delete it and record again.')));
      }
    }
  }

  Future<void> _pickPhoto() async {
    final img = await widget.picker.pickImage(
        source: ImageSource.gallery, maxWidth: 1200, maxHeight: 1200);
    if (img == null) return;
    final dest = '${store.photoDir()}/${word.id}.jpg';
    await File(img.path).copy(dest);
    store.settings.photoOverrides[word.id] = dest;
    await store.saveSettings();
    widget.onChanged();
    if (mounted) setState(() {});
  }

  Future<void> _removePhoto() async {
    store.settings.photoOverrides.remove(word.id);
    await store.saveSettings();
    widget.onChanged();
    if (mounted) setState(() {});
  }

  Future<void> _replaceFromCatalog() async {
    final activeIds = store.settings.activeWordIds.toSet();
    final options = [...starterWords, ...catalogWords]
        .where((w) => !activeIds.contains(w.id))
        .toList();
    final chosen = await showDialog<WordEntry>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Replace with…'),
        children: [
          for (final o in options)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, o),
              child: Text('${o.emoji}  ${o.en} · ${o.ro} · ${o.es}'),
            ),
        ],
      ),
    );
    if (chosen == null) return;
    _swapTo(chosen.id);
  }

  Future<void> _replaceWithCustom() async {
    final en = TextEditingController();
    final ro = TextEditingController();
    final es = TextEditingController();
    final emoji = TextEditingController(text: '⭐');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('My own word'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: emoji, decoration: const InputDecoration(labelText: 'Emoji / symbol')),
            TextField(controller: en, decoration: const InputDecoration(labelText: 'English')),
            TextField(controller: ro, decoration: const InputDecoration(labelText: 'Romanian')),
            TextField(controller: es, decoration: const InputDecoration(labelText: 'Spanish (your regional form)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
        ],
      ),
    );
    if (ok != true || en.text.trim().isEmpty) return;
    final custom = WordEntry(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      emoji: emoji.text.trim().isEmpty ? '⭐' : emoji.text.trim(),
      en: en.text.trim(),
      ro: ro.text.trim().isEmpty ? en.text.trim() : ro.text.trim(),
      es: es.text.trim().isEmpty ? en.text.trim() : es.text.trim(),
      isCustom: true,
    );
    store.settings.customWords.add(custom);
    _swapTo(custom.id);
  }

  Future<void> _swapTo(String newId) async {
    final idx = store.settings.activeWordIds.indexOf(word.id);
    if (idx >= 0) store.settings.activeWordIds[idx] = newId;
    await store.saveSettings();
    widget.onChanged();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final variant = store.settings.spanishVariantKey;
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${word.emoji}  ${word.en} · ${word.ro} · ${word.esFor(variant)}',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Text('Family voice recordings',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          const Text(
              'Record a voice saying the word once, warmly and slowly. Recorded voices are preferred over the device voice. The third slot is for any other voice your family has the right to use (a grandparent, a friend...) — rename it in Settings.'),
          if (kIsWeb) ...[
            const SizedBox(height: 4),
            Text(
                'Recordings save into this browser on this device only — never uploaded. Clearing browser data would erase them.',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
          ],
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: [
              for (final p in Store.voiceProfiles)
                ButtonSegment(
                    value: p, label: Text(store.settings.voiceLabel(p))),
            ],
            selected: {_profile},
            onSelectionChanged: (sel) => setState(() => _profile = sel.first),
          ),
          const SizedBox(height: 4),
          for (final lang in ['en', 'ro', 'es'])
            Row(
              children: [
                SizedBox(width: 90, child: Text(_langName(lang))),
                IconButton(
                  icon: Icon(
                    _recordingLang == lang ? Icons.stop_circle : Icons.mic,
                    color: _recordingLang == lang ? Colors.red : null,
                  ),
                  onPressed: () => _toggleRecording(lang),
                ),
                if (store.hasRecording(word.id, lang, profile: _profile)) ...[
                  IconButton(
                      icon: const Icon(Icons.play_arrow),
                      onPressed: () => _play(lang)),
                  IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        await store.deleteRecording(word.id, lang,
                            profile: _profile);
                        widget.onChanged();
                        setState(() {});
                      }),
                ],
              ],
            ),
          const Divider(height: 32),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!kIsWeb)
                OutlinedButton.icon(
                  icon: const Icon(Icons.photo),
                  label: const Text('Use a photo from home'),
                  onPressed: _pickPhoto,
                ),
              if (store.photoFor(word.id) != null)
                OutlinedButton.icon(
                  icon: const Icon(Icons.undo),
                  label: const Text('Back to built-in picture'),
                  onPressed: _removePhoto,
                ),
              OutlinedButton.icon(
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Replace from word list'),
                onPressed: _replaceFromCatalog,
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.edit),
                label: const Text('Replace with my own word'),
                onPressed: _replaceWithCustom,
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _langName(String code) => switch (code) {
        'ro' => 'Romanian',
        'es' => 'Spanish',
        _ => 'English',
      };
}
