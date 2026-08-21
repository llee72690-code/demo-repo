import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import 'store.dart';

/// Listens briefly after the repeat invitation and decides — very gently —
/// whether the child vocalized.
///
/// DEVELOPMENTAL SAFETY: this never judges pronunciation. It only measures
/// whether sound happened. Any vocalization, partial word, or approximation
/// counts as a valid attempt. When unsure, we record 'detected'
/// ("attempt detected"), never "missed" or "wrong".
///
/// PRIVACY: audio is analyzed in the moment via microphone level only; the
/// temporary capture file is deleted immediately and nothing is uploaded.
class AttemptListener {
  AttemptListener(this.store);

  final Store store;
  final AudioRecorder _recorder = AudioRecorder();

  /// Returns 'clear', 'detected', or 'none'.
  /// Returns null when the microphone is paused by the parent or unavailable
  /// (in that case no attempt data is recorded at all).
  Future<String?> listen({Duration window = const Duration(seconds: 5)}) async {
    if (store.settings.micPaused) return null;
    try {
      if (!await _recorder.hasPermission()) return null;
      final tmp = await getTemporaryDirectory();
      final path = '${tmp.path}/attempt_probe.m4a';
      await _recorder.start(const RecordConfig(), path: path);

      var voicedFrames = 0;
      var frames = 0;
      final sub = _recorder
          .onAmplitudeChanged(const Duration(milliseconds: 250))
          .listen((amp) {
        frames++;
        // dBFS: 0 is max loudness; quiet rooms sit far below -35.
        if (amp.current > -25) voicedFrames++;
      });
      await Future<void>.delayed(window);
      await sub.cancel();
      await _recorder.stop();
      final f = File(path);
      if (await f.exists()) await f.delete(); // keep nothing

      if (frames == 0) return null;
      if (voicedFrames >= 4) return 'clear';
      if (voicedFrames >= 1) return 'detected';
      return 'none';
    } catch (_) {
      return null;
    }
  }

  Future<void> dispose() => _recorder.dispose();
}
