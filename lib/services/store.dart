import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/starter_words.dart';
import '../models/events.dart';
import '../models/plan.dart';
import '../models/settings.dart';
import '../models/word.dart';

/// All persistence. Everything lives in the app's private documents folder
/// on the device: no cloud, no account, no uploads, ever.
///
/// In a web browser the same data (settings, history, plan, and voice
/// recordings) is kept in the browser's local storage on that device only —
/// still never uploaded anywhere. Clearing the browser's site data erases it.
class Store {
  Store._(this._dir, this._prefs);

  final Directory? _dir; // native storage; null on web
  final SharedPreferences? _prefs; // web storage; null on native

  static Store? _instance;
  AppSettings settings = AppSettings();
  WeeklyPlan? currentPlan;
  List<ActivityEvent> _events = [];

  static Future<Store> load() async {
    if (_instance != null) return _instance!;
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final store = Store._(null, prefs);
      store._loadAllWeb();
      _instance = store;
      return store;
    }
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/tiny_talker');
    await dir.create(recursive: true);
    await Directory('${dir.path}/recordings').create(recursive: true);
    await Directory('${dir.path}/photos').create(recursive: true);
    final store = Store._(dir, null);
    await store._loadAll();
    _instance = store;
    return store;
  }

  File get _settingsFile => File('${_dir!.path}/settings.json');
  File get _eventsFile => File('${_dir!.path}/events.jsonl');
  File get _planFile => File('${_dir!.path}/plan.json');

  Future<void> _loadAll() async {
    if (await _settingsFile.exists()) {
      settings = AppSettings.fromJson(
          jsonDecode(await _settingsFile.readAsString()) as Map<String, dynamic>);
    }
    if (settings.activeWordIds.isEmpty) {
      settings.activeWordIds = starterWords.map((w) => w.id).toList();
    }
    if (await _eventsFile.exists()) {
      _events = (await _eventsFile.readAsLines())
          .where((l) => l.trim().isNotEmpty)
          .map((l) =>
              ActivityEvent.fromJson(jsonDecode(l) as Map<String, dynamic>))
          .toList();
    }
    if (await _planFile.exists()) {
      currentPlan = WeeklyPlan.fromJson(
          jsonDecode(await _planFile.readAsString()) as Map<String, dynamic>);
    }
  }

  void _loadAllWeb() {
    final s = _prefs!.getString('settings');
    if (s != null) {
      settings = AppSettings.fromJson(jsonDecode(s) as Map<String, dynamic>);
    }
    if (settings.activeWordIds.isEmpty) {
      settings.activeWordIds = starterWords.map((w) => w.id).toList();
    }
    final ev = _prefs.getString('events');
    if (ev != null) {
      _events = (jsonDecode(ev) as List)
          .map((e) =>
              ActivityEvent.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    final p = _prefs.getString('plan');
    if (p != null) {
      currentPlan =
          WeeklyPlan.fromJson(jsonDecode(p) as Map<String, dynamic>);
    }
  }

  Future<void> saveSettings() async {
    if (_prefs != null) {
      await _prefs.setString('settings', jsonEncode(settings.toJson()));
      return;
    }
    if (_dir == null) return;
    await _settingsFile.writeAsString(jsonEncode(settings.toJson()));
  }

  Future<void> savePlan(WeeklyPlan plan) async {
    currentPlan = plan;
    if (_prefs != null) {
      await _prefs.setString('plan', jsonEncode(plan.toJson()));
      return;
    }
    if (_dir == null) return;
    await _planFile.writeAsString(jsonEncode(plan.toJson()));
  }

  List<ActivityEvent> get events => List.unmodifiable(_events);

  Future<void> logEvent(ActivityEvent event) async {
    _events.add(event);
    if (_prefs != null) {
      await _prefs.setString(
          'events', jsonEncode(_events.map((e) => e.toJson()).toList()));
      return;
    }
    if (_dir == null) return;
    await _eventsFile.writeAsString('${jsonEncode(event.toJson())}\n',
        mode: FileMode.append);
  }

  /// Parent control: erase all activity history.
  Future<void> deleteHistory() async {
    _events = [];
    if (_prefs != null) {
      await _prefs.remove('events');
      return;
    }
    if (_dir == null) return;
    if (await _eventsFile.exists()) await _eventsFile.delete();
  }

  /// Parent control: export history as a JSON file and return its path.
  Future<String> exportHistory() async {
    if (_dir == null) return '';
    final out = File('${_dir.path}/tiny_talker_history_export.json');
    await out.writeAsString(jsonEncode({
      'exportedAt': DateTime.now().toIso8601String(),
      'events': _events.map((e) => e.toJson()).toList(),
    }));
    return out.path;
  }

  // ---- Words ----

  /// The currently active words, resolved to entries and with caregiver
  /// names applied.
  List<WordEntry> get activeWords {
    final result = <WordEntry>[];
    for (final id in settings.activeWordIds) {
      final w = findWord(id, custom: settings.customWords);
      if (w == null) continue;
      if (w.isCaregiver) {
        final name = w.id == 'mommy' ? settings.caregiver1 : settings.caregiver2;
        result.add(WordEntry(
          id: w.id,
          emoji: w.emoji,
          en: name,
          ro: name,
          es: name,
          familiarity: w.familiarity,
          isCaregiver: true,
        ));
      } else {
        result.add(w);
      }
    }
    return result;
  }

  String? photoFor(String wordId) => settings.photoOverrides[wordId];

  // ---- Family voice recordings ----
  //
  // Three named recording slots per word and language:
  //   'caregiver1' (e.g. Mama), 'caregiver2' (e.g. Dada), and 'guest' —
  // a slot for any other voice the family has the right to use (a
  // grandparent, a friend, licensed audio the family owns...).

  static const voiceProfiles = ['caregiver1', 'caregiver2', 'guest'];

  static String _recKey(String wordId, String lang, String profile) =>
      'rec_${wordId}_${lang}_$profile';

  String recordingPath(String wordId, String lang,
          {String profile = 'caregiver1'}) =>
      _dir == null
          ? ''
          : '${_dir.path}/recordings/${wordId}_${lang}_$profile.m4a';

  bool hasRecording(String wordId, String lang,
      {String profile = 'caregiver1'}) {
    if (_prefs != null) {
      return _prefs.containsKey(_recKey(wordId, lang, profile));
    }
    return _dir != null &&
        File(recordingPath(wordId, lang, profile: profile)).existsSync();
  }

  /// Browsers record in different containers (Safari/iPhone: MP4, Chrome:
  /// WebM, Firefox: Ogg). A wrong label makes playback fail silently, so
  /// identify the real format from the first bytes of the audio itself.
  static String sniffAudioMime(Uint8List b, String fallback) {
    if (b.length > 8 &&
        b[4] == 0x66 && b[5] == 0x74 && b[6] == 0x79 && b[7] == 0x70) {
      return 'audio/mp4'; // 'ftyp'
    }
    if (b.length > 4 &&
        b[0] == 0x1A && b[1] == 0x45 && b[2] == 0xDF && b[3] == 0xA3) {
      return 'audio/webm'; // EBML
    }
    if (b.length > 3 && b[0] == 0x4F && b[1] == 0x67 && b[2] == 0x67) {
      return 'audio/ogg'; // 'OggS'
    }
    return fallback;
  }

  /// Web only: store a finished browser recording as a data URL, so it
  /// survives page reloads. Still local to this browser — never uploaded.
  Future<void> saveRecordingBytes(String wordId, String lang,
      {required String profile,
      required Uint8List bytes,
      required String mime}) async {
    if (_prefs == null) return;
    await _prefs.setString(_recKey(wordId, lang, profile),
        'data:${sniffAudioMime(bytes, mime)};base64,${base64Encode(bytes)}');
  }

  /// Web only: the stored recording as a playable data URL. Recordings saved
  /// by earlier versions may carry a wrong format label; re-derive it from
  /// the audio bytes so they play instead of failing silently.
  String? recordingDataUrl(String wordId, String lang,
      {String profile = 'caregiver1'}) {
    final raw = _prefs?.getString(_recKey(wordId, lang, profile));
    if (raw == null) return null;
    final comma = raw.indexOf(',');
    final semi = raw.indexOf(';');
    if (comma < 0 || semi < 5 || semi > comma) return raw;
    final labeled = raw.substring(5, semi); // after 'data:'
    final payload = raw.substring(comma + 1);
    final sampleLen = min(16, (payload.length ~/ 4) * 4);
    if (sampleLen < 8) return raw;
    final sniffed =
        sniffAudioMime(base64Decode(payload.substring(0, sampleLen)), labeled);
    if (sniffed == labeled) return raw;
    return 'data:$sniffed;base64,$payload';
  }

  /// True if any of the three recording slots has audio for this word+language.
  bool hasAnyRecording(String wordId, String lang) =>
      voiceProfiles.any((p) => hasRecording(wordId, lang, profile: p));

  /// Voice profiles that have at least one recording anywhere — these are
  /// the candidates the voice-comparison experiment can rotate through.
  Set<String> profilesWithRecordings() {
    final result = <String>{};
    if (_prefs != null) {
      for (final key in _prefs.getKeys()) {
        if (!key.startsWith('rec_')) continue;
        for (final p in voiceProfiles) {
          if (key.endsWith('_$p')) result.add(p);
        }
      }
      return result;
    }
    if (_dir == null) return result;
    final dir = Directory('${_dir.path}/recordings');
    if (!dir.existsSync()) return result;
    for (final f in dir.listSync()) {
      final name = f.uri.pathSegments.last;
      for (final p in voiceProfiles) {
        if (name.endsWith('_$p.m4a')) result.add(p);
      }
    }
    return result;
  }

  Future<void> deleteRecording(String wordId, String lang,
      {String profile = 'caregiver1'}) async {
    if (_prefs != null) {
      await _prefs.remove(_recKey(wordId, lang, profile));
      return;
    }
    if (_dir == null) return;
    final f = File(recordingPath(wordId, lang, profile: profile));
    if (await f.exists()) await f.delete();
  }

  String photoDir() => _dir == null ? '' : '${_dir.path}/photos';

  // ---- Daily usage (to enforce the 6-minute daily cap) ----

  int secondsUsedToday(DateTime now) {
    var ms = 0;
    for (final e in _events) {
      if (e.type == 'session_end' &&
          e.time.year == now.year &&
          e.time.month == now.month &&
          e.time.day == now.day) {
        ms += e.durationMs ?? 0;
      }
    }
    return ms ~/ 1000;
  }
}
