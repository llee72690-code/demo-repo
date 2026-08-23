import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tiny_talker/services/store.dart';

// Browsers record voice in different audio containers. Mislabeling one makes
// the play button silently do nothing (the iPhone "minge" bug), so the format
// must be identified from the audio bytes themselves.
void main() {
  group('audio format sniffing', () {
    test('recognizes iPhone/Safari MP4 audio', () {
      final mp4 = Uint8List.fromList(
          [0, 0, 0, 24, 0x66, 0x74, 0x79, 0x70, 0, 0, 0, 0]); // ....ftyp
      expect(Store.sniffAudioMime(mp4, 'audio/webm'), 'audio/mp4');
    });

    test('recognizes Chrome/Android WebM audio', () {
      final webm =
          Uint8List.fromList([0x1A, 0x45, 0xDF, 0xA3, 0, 0, 0, 0, 0]);
      expect(Store.sniffAudioMime(webm, 'audio/mp4'), 'audio/webm');
    });

    test('recognizes Firefox Ogg audio', () {
      final ogg = Uint8List.fromList([0x4F, 0x67, 0x67, 0x53, 0, 0, 0, 0]);
      expect(Store.sniffAudioMime(ogg, 'audio/webm'), 'audio/ogg');
    });

    test('falls back to the given label when the format is unknown', () {
      final junk = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8, 9]);
      expect(Store.sniffAudioMime(junk, 'audio/webm'), 'audio/webm');
    });
  });
}
