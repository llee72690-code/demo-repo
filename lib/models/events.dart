/// One privately-stored activity record. Never shown to the child.
///
/// Types:
///  - 'tap'        child tapped a picture (durationMs = time spent on it)
///  - 'attempt'    the repeat invitation was answered; [quality] says how
///  - 'session_end' a child session finished (durationMs = session length)
///
/// Attempt quality is deliberately gentle. A 2-year-old is never marked
/// right or wrong: 'clear' = confident vocalization, 'detected' = some
/// vocalization (used whenever we are unsure), 'none' = no response.
class ActivityEvent {
  const ActivityEvent({
    required this.timestampMs,
    required this.type,
    this.wordId,
    this.language,
    this.quality,
    this.durationMs,
    this.sessionId,
    this.voiceSource,
  });

  final int timestampMs;
  final String type;
  final String? wordId;
  final String? language;
  final String? quality; // 'clear' | 'detected' | 'none'
  final int? durationMs;
  final String? sessionId;

  /// Which voice spoke the invitation this attempt answered:
  /// 'caregiver1' | 'caregiver2' | 'guest' | 'device'.
  /// Used by the optional voice-comparison experiment.
  final String? voiceSource;

  DateTime get time => DateTime.fromMillisecondsSinceEpoch(timestampMs);

  Map<String, dynamic> toJson() => {
        'ts': timestampMs,
        'type': type,
        if (wordId != null) 'wordId': wordId,
        if (language != null) 'language': language,
        if (quality != null) 'quality': quality,
        if (durationMs != null) 'durationMs': durationMs,
        if (sessionId != null) 'sessionId': sessionId,
        if (voiceSource != null) 'voiceSource': voiceSource,
      };

  factory ActivityEvent.fromJson(Map<String, dynamic> json) => ActivityEvent(
        timestampMs: json['ts'] as int,
        type: json['type'] as String,
        wordId: json['wordId'] as String?,
        language: json['language'] as String?,
        quality: json['quality'] as String?,
        durationMs: json['durationMs'] as int?,
        sessionId: json['sessionId'] as String?,
        voiceSource: json['voiceSource'] as String?,
      );
}
