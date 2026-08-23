import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';

import '../models/settings.dart';
import '../models/word.dart';
import 'store.dart';

/// Everything the child hears. Family recordings are preferred when the
/// family chose them; the device's built-in offline voices cover the rest.
class AudioService {
  AudioService(this.store);

  final Store store;
  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _filePlayer = AudioPlayer();
  final AudioPlayer _effectPlayer = AudioPlayer();
  bool _initialized = false;
  final Map<String, bool> _localeAvailable = {};

  static const ttsLocales = {'en': 'en-US', 'ro': 'ro-RO'};

  Future<void> init() async {
    if (_initialized) return;
    await _tts.awaitSpeakCompletion(true);
    // Slow, clear speech suits a 2-year-old.
    await _tts.setSpeechRate(0.4);
    _initialized = true;
  }

  String _localeFor(String lang) {
    if (lang == 'es') return spanishVariantTtsLocale[store.settings.spanishVariant]!;
    return ttsLocales[lang] ?? 'en-US';
  }

  /// Higher pitch reads as warm and sing-songy to toddlers — the quality
  /// families like in presenters such as Ms. Rachel — without needing any
  /// cloud voice service (the app stays fully offline).
  double _pitchFor(String profile) =>
      profile == 'playful' || store.settings.playfulDeviceVoice ? 1.35 : 1.0;

  /// Speak one word in one language and return which voice actually spoke:
  /// the requested profile when its recording exists, otherwise 'device'.
  ///
  /// [profile] may be 'caregiver1' | 'caregiver2' | 'guest' | 'device' |
  /// 'playful' (the high-pitched device voice), or 'any' to use whichever
  /// family recording exists (slot order).
  Future<String> playWord(WordEntry word, String lang,
      {String profile = 'any'}) async {
    await init();
    final mode = store.settings.voiceMode;
    String? chosen;
    if (mode != VoiceMode.device &&
        profile != 'device' &&
        profile != 'playful') {
      if (profile == 'any') {
        for (final p in Store.voiceProfiles) {
          if (store.hasRecording(word.id, lang, profile: p)) {
            chosen = p;
            break;
          }
        }
      } else if (store.hasRecording(word.id, lang, profile: profile)) {
        chosen = profile;
      }
    }
    if (chosen != null) {
      await _filePlayer.setVolume(store.settings.speechVolume);
      if (kIsWeb) {
        final url =
            store.recordingDataUrl(word.id, lang, profile: chosen);
        if (url != null) await _filePlayer.play(UrlSource(url));
      } else {
        await _filePlayer.play(DeviceFileSource(
            store.recordingPath(word.id, lang, profile: chosen)));
      }
      await _filePlayer.onPlayerComplete.first
          .timeout(const Duration(seconds: 6), onTimeout: () {});
      return chosen;
    }
    await _speakSafely(
        word.textFor(lang, spanishVariant: store.settings.spanishVariantKey),
        lang,
        store.settings.speechVolume,
        pitch: _pitchFor(profile));
    return profile == 'playful' ? 'playful' : 'device';
  }

  /// A wrong-language voice reading Romanian or Spanish text teaches the
  /// child WRONG sounds — worse than silence. If the device has no voice for
  /// the language, skip speaking instead of mangling. English is always
  /// attempted (a device without any English voice is vanishingly rare).
  Future<bool> _canSpeak(String lang) async {
    if (lang == 'en') return true;
    final locale = _localeFor(lang);
    final cached = _localeAvailable[locale];
    if (cached != null) return cached;
    var available = true;
    try {
      final result = await _tts
          .isLanguageAvailable(locale)
          .timeout(const Duration(seconds: 3), onTimeout: () => true);
      available = result != false;
    } catch (_) {
      // If the check itself fails, err on the side of speaking.
      available = true;
    }
    _localeAvailable[locale] = available;
    return available;
  }

  /// Speak with a timeout so a missing voice (e.g. in a web preview or on a
  /// device without a Romanian voice installed) can never freeze the child's
  /// session.
  Future<void> _speakSafely(String text, String lang, double volume,
      {double pitch = 1.0}) async {
    try {
      if (!await _canSpeak(lang)) return;
      await _tts.setLanguage(_localeFor(lang));
      await _tts.setPitch(pitch);
      await _tts.setVolume(volume);
      await _tts
          .speak(text)
          .timeout(const Duration(seconds: 8), onTimeout: () => null);
    } catch (_) {
      // Sound problems must never break play.
    }
  }

  /// Play the word in all three languages with a short pause between each.
  Future<void> playAllLanguages(WordEntry word, List<String> order,
      {String profile = 'any'}) async {
    for (var i = 0; i < order.length; i++) {
      await playWord(word, order[i], profile: profile);
      if (i < order.length - 1) {
        await Future<void>.delayed(const Duration(milliseconds: 900));
      }
    }
  }

  /// Gentle spoken invitation to repeat one word, in the given language.
  Future<void> speakInvitation(WordEntry word, String lang,
      {String profile = 'device'}) async {
    await init();
    final text = word.textFor(lang, spanishVariant: store.settings.spanishVariantKey);
    final phrase = switch (lang) {
      'ro' => 'Poți spune $text?',
      'es' => '¿Puedes decir $text?',
      _ => 'Can you say $text?',
    };
    await _speakSafely(phrase, lang, store.settings.speechVolume,
        pitch: _pitchFor(profile));
  }

  /// Warm praise — used for every attempt, and for good listening too.
  /// Never negative; the child is never told they are wrong.
  Future<void> speakPraise(String lang,
      {bool forListening = false, String profile = 'device'}) async {
    await init();
    final phrase = switch (lang) {
      'ro' => forListening ? 'Bravo că asculți!' : 'Bravo!',
      'es' => forListening ? '¡Qué bien escuchas!' : '¡Muy bien!',
      _ => forListening ? 'Great listening!' : 'Yay! Well done!',
    };
    await _speakSafely(phrase, lang, store.settings.praiseVolume,
        pitch: _pitchFor(profile));
  }

  /// Simple synthesized chimes (no bundled audio assets needed).
  Future<void> playChime({bool goodbye = false}) async {
    final vol = store.settings.effectsVolume;
    if (vol <= 0) return;
    try {
      final path = await _chimeFile(goodbye: goodbye);
      await _effectPlayer.setVolume(vol);
      await _effectPlayer.play(DeviceFileSource(path));
    } catch (_) {
      // Effects are decorative; never let them break the child's session.
    }
  }

  Future<String> _chimeFile({required bool goodbye}) async {
    final tmp = await getTemporaryDirectory();
    final file = File('${tmp.path}/${goodbye ? 'chime_bye' : 'chime_hi'}.wav');
    if (await file.exists()) return file.path;
    final notes = goodbye ? [660.0, 550.0, 440.0] : [523.25, 659.25, 783.99];
    await file.writeAsBytes(_wavBlips(notes));
    return file.path;
  }

  /// Generate a tiny WAV of soft sine blips at the given frequencies.
  static Uint8List _wavBlips(List<double> freqs,
      {int sampleRate = 22050, double noteSeconds = 0.18}) {
    final samplesPerNote = (sampleRate * noteSeconds).round();
    final total = samplesPerNote * freqs.length;
    final data = Int16List(total);
    for (var n = 0; n < freqs.length; n++) {
      for (var i = 0; i < samplesPerNote; i++) {
        final t = i / sampleRate;
        final envelope = sin(pi * i / samplesPerNote); // soft fade in/out
        final v = sin(2 * pi * freqs[n] * t) * envelope * 0.5;
        data[n * samplesPerNote + i] = (v * 32767).round();
      }
    }
    final byteData = data.buffer.asUint8List();
    final header = BytesBuilder();
    void writeString(String s) => header.add(s.codeUnits);
    void write32(int v) =>
        header.add([v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >> 24) & 0xff]);
    void write16(int v) => header.add([v & 0xff, (v >> 8) & 0xff]);
    writeString('RIFF');
    write32(36 + byteData.length);
    writeString('WAVE');
    writeString('fmt ');
    write32(16);
    write16(1); // PCM
    write16(1); // mono
    write32(sampleRate);
    write32(sampleRate * 2);
    write16(2);
    write16(16);
    writeString('data');
    write32(byteData.length);
    header.add(byteData);
    return header.toBytes();
  }

  Future<void> stop() async {
    await _tts.stop();
    await _filePlayer.stop();
  }
}
