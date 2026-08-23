// The weekly lesson plan the app builds for parents from the previous
// seven days of activity. Parent-only; the child never sees any of this.

class ActivitySpec {
  const ActivitySpec({required this.wordIds, this.note = ''});
  final List<String> wordIds; // 3–5 pictures per activity
  final String note;

  Map<String, dynamic> toJson() => {'wordIds': wordIds, 'note': note};
  factory ActivitySpec.fromJson(Map<String, dynamic> json) => ActivitySpec(
        wordIds: (json['wordIds'] as List).cast<String>(),
        note: json['note'] as String? ?? '',
      );
}

class DayPlan {
  const DayPlan({required this.dateIso, required this.activities, this.newWordIds = const []});
  final String dateIso; // yyyy-mm-dd
  final List<ActivitySpec> activities;
  final List<String> newWordIds; // max 2 per day

  Map<String, dynamic> toJson() => {
        'date': dateIso,
        'activities': activities.map((a) => a.toJson()).toList(),
        'newWordIds': newWordIds,
      };
  factory DayPlan.fromJson(Map<String, dynamic> json) => DayPlan(
        dateIso: json['date'] as String,
        activities: (json['activities'] as List)
            .map((e) => ActivitySpec.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        newWordIds: (json['newWordIds'] as List?)?.cast<String>() ?? [],
      );
}

class DinnerWord {
  const DinnerWord({
    required this.wordId,
    required this.language,
    required this.moment,
    required this.ifNoResponse,
  });
  final String wordId;
  final String language;
  final String moment; // exactly when during dinner to use it
  final String ifNoResponse;

  Map<String, dynamic> toJson() => {
        'wordId': wordId,
        'language': language,
        'moment': moment,
        'ifNoResponse': ifNoResponse,
      };
  factory DinnerWord.fromJson(Map<String, dynamic> json) => DinnerWord(
        wordId: json['wordId'] as String,
        language: json['language'] as String,
        moment: json['moment'] as String,
        ifNoResponse: json['ifNoResponse'] as String,
      );
}

class ReplacementNote {
  const ReplacementNote({
    required this.replacedWordId,
    required this.replacementWordId,
    required this.reason,
  });
  final String replacedWordId;
  final String replacementWordId;
  final String reason;

  Map<String, dynamic> toJson() => {
        'replaced': replacedWordId,
        'replacement': replacementWordId,
        'reason': reason,
      };
  factory ReplacementNote.fromJson(Map<String, dynamic> json) => ReplacementNote(
        replacedWordId: json['replaced'] as String,
        replacementWordId: json['replacement'] as String,
        reason: json['reason'] as String,
      );
}

/// Attempts per voice source over the week, for the optional
/// voice-comparison experiment (which voice does the child respond to most?).
class VoiceSourceStat {
  const VoiceSourceStat({
    required this.source,
    required this.invitations,
    required this.responses,
  });
  final String source; // 'caregiver1' | 'caregiver2' | 'guest' | 'device'
  final int invitations;
  final int responses;

  double get responseRate => invitations == 0 ? 0 : responses / invitations;

  Map<String, dynamic> toJson() => {
        'source': source,
        'invitations': invitations,
        'responses': responses,
      };
  factory VoiceSourceStat.fromJson(Map<String, dynamic> json) =>
      VoiceSourceStat(
        source: json['source'] as String,
        invitations: json['invitations'] as int,
        responses: json['responses'] as int,
      );
}

class WeeklyPlan {
  const WeeklyPlan({
    required this.generatedAtMs,
    required this.days,
    required this.dinnerWords,
    required this.replacements,
    required this.addedWordIds,
    required this.repeatedWordIds,
    required this.notes,
    required this.engagementSentence,
    this.laggingLanguage,
    this.voiceStats = const [],
    this.voiceSentence = '',
  });

  final int generatedAtMs;
  final List<DayPlan> days;
  final List<DinnerWord> dinnerWords;
  final List<ReplacementNote> replacements;
  final List<String> addedWordIds;
  final List<String> repeatedWordIds;

  /// Parent-facing observations, e.g. "material may be too easy" alerts.
  final List<String> notes;

  /// One final sentence on whether any language appears to be declining.
  final String engagementSentence;

  /// Language receiving fewer attempts than the other two, if any.
  /// No new words are introduced in this language this week.
  final String? laggingLanguage;

  /// Voice-comparison results (empty when the experiment is off or has
  /// too little data yet).
  final List<VoiceSourceStat> voiceStats;
  final String voiceSentence;

  Map<String, dynamic> toJson() => {
        'generatedAtMs': generatedAtMs,
        'days': days.map((d) => d.toJson()).toList(),
        'dinnerWords': dinnerWords.map((d) => d.toJson()).toList(),
        'replacements': replacements.map((r) => r.toJson()).toList(),
        'addedWordIds': addedWordIds,
        'repeatedWordIds': repeatedWordIds,
        'notes': notes,
        'engagementSentence': engagementSentence,
        'laggingLanguage': laggingLanguage,
        'voiceStats': voiceStats.map((v) => v.toJson()).toList(),
        'voiceSentence': voiceSentence,
      };

  factory WeeklyPlan.fromJson(Map<String, dynamic> json) => WeeklyPlan(
        generatedAtMs: json['generatedAtMs'] as int,
        days: (json['days'] as List)
            .map((e) => DayPlan.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        dinnerWords: (json['dinnerWords'] as List)
            .map((e) => DinnerWord.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        replacements: (json['replacements'] as List)
            .map((e) => ReplacementNote.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        addedWordIds: (json['addedWordIds'] as List?)?.cast<String>() ?? [],
        repeatedWordIds: (json['repeatedWordIds'] as List?)?.cast<String>() ?? [],
        notes: (json['notes'] as List?)?.cast<String>() ?? [],
        engagementSentence: json['engagementSentence'] as String? ?? '',
        laggingLanguage: json['laggingLanguage'] as String?,
        voiceStats: (json['voiceStats'] as List?)
                ?.map((e) =>
                    VoiceSourceStat.fromJson(Map<String, dynamic>.from(e)))
                .toList() ??
            [],
        voiceSentence: json['voiceSentence'] as String? ?? '',
      );
}
