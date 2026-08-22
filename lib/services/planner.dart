import '../models/events.dart';
import '../models/plan.dart';
import '../models/word.dart';

/// Builds the next week's lesson plan from the previous seven days of
/// activity. Pure logic — no I/O — so every rule is unit-testable.
///
/// Priority order (per the family's specification):
///  1. Familiar words the child heard but did not attempt, or found
///     difficult, during the previous week.
///  2. Words the child has not heard for four days or more.
///  3. New words — never more than two per day.
///
/// Additional rules implemented here:
///  - A word with no attempt on three different days is temporarily replaced
///    by an easier, more familiar object, and the parent is told why.
///  - If one language receives fewer attempts than the other two, no new
///    words are introduced in it; familiar words are repeated instead.
///  - If the child spent more than 90 seconds happily tapping one object,
///    the parent is told the material may be too easy.
class WeeklyPlanner {
  WeeklyPlanner({
    required this.activeWords,
    required this.allEvents,
    required this.now,
    this.languages = const ['en', 'ro', 'es'],
    this.voiceLabels = const {},
    this.focusLanguage,
  });

  final List<WordEntry> activeWords;
  final List<ActivityEvent> allEvents;
  final DateTime now;
  final List<String> languages;

  /// Optional display names for voice sources (e.g. 'caregiver1' -> 'Mama').
  final Map<String, String> voiceLabels;

  /// Language the family chose to encourage ('en' | 'ro' | 'es'), if any.
  final String? focusLanguage;

  static const languageNames = {
    'en': 'English',
    'ro': 'Romanian',
    'es': 'Spanish'
  };

  /// Minimum invitations per voice before the comparison says anything.
  /// Below this, differences are noise, not preference.
  static const int minInvitationsPerVoice = 5;

  static const int maxNewWordsPerDay = 2;
  static const int replaceAfterSilentDays = 3;
  static const int staleAfterDays = 4;
  static const int tooEasyThresholdMs = 90 * 1000;

  late final DateTime _weekAgo = now.subtract(const Duration(days: 7));
  late final DateTime _twoWeeksAgo = now.subtract(const Duration(days: 14));

  List<ActivityEvent> get _lastWeek =>
      allEvents.where((e) => e.time.isAfter(_weekAgo)).toList();
  List<ActivityEvent> get _previousWeek => allEvents
      .where((e) => e.time.isAfter(_twoWeeksAgo) && !e.time.isAfter(_weekAgo))
      .toList();

  WeeklyPlan build() {
    final wordById = {for (final w in activeWords) w.id: w};
    final lastWeek = _lastWeek;

    // ---- Per-word statistics over the previous 7 days ----
    final heardDays = <String, Set<String>>{}; // wordId -> distinct days heard
    final silentDays = <String, Set<String>>{}; // days heard with no attempt
    final attempts = <String, int>{};
    final noResponses = <String, int>{};
    final tapMsPerWordDay = <String, int>{}; // "wordId|day" -> total ms

    final attemptDaysByWord = <String, Set<String>>{};
    for (final e in lastWeek) {
      final day = _dayKey(e.time);
      if (e.type == 'attempt' && e.wordId != null) {
        if (e.quality == 'none') {
          noResponses[e.wordId!] = (noResponses[e.wordId!] ?? 0) + 1;
        } else {
          attempts[e.wordId!] = (attempts[e.wordId!] ?? 0) + 1;
          (attemptDaysByWord[e.wordId!] ??= {}).add(day);
        }
      }
      if (e.type == 'tap' && e.wordId != null) {
        (heardDays[e.wordId!] ??= {}).add(day);
        final key = '${e.wordId!}|$day';
        tapMsPerWordDay[key] = (tapMsPerWordDay[key] ?? 0) + (e.durationMs ?? 0);
      }
    }
    for (final wordId in heardDays.keys) {
      for (final day in heardDays[wordId]!) {
        if (!(attemptDaysByWord[wordId]?.contains(day) ?? false)) {
          (silentDays[wordId] ??= {}).add(day);
        }
      }
    }

    // Last time each word was ever heard (all history, not just 7 days).
    final lastHeard = <String, DateTime>{};
    for (final e in allEvents) {
      if (e.type == 'tap' && e.wordId != null) {
        final t = e.time;
        if (lastHeard[e.wordId!] == null || t.isAfter(lastHeard[e.wordId!]!)) {
          lastHeard[e.wordId!] = t;
        }
      }
    }

    // ---- Rule: temporary replacement after 3 silent days ----
    final replacements = <ReplacementNote>[];
    final replacedIds = <String>{};
    final availableEasier = activeWords
        .where((w) => (lastHeard[w.id] != null) && (attempts[w.id] ?? 0) > 0)
        .toList()
      ..sort((a, b) => b.familiarity.compareTo(a.familiarity));
    for (final w in activeWords) {
      if ((silentDays[w.id]?.length ?? 0) >= replaceAfterSilentDays) {
        final easier = availableEasier.firstWhere(
          (c) =>
              c.id != w.id &&
              c.familiarity >= w.familiarity &&
              !replacedIds.contains(c.id),
          orElse: () => WordEntry(
              id: '', emoji: '', en: '', ro: '', es: '', familiarity: 0),
        );
        if (easier.id.isNotEmpty) {
          replacedIds.add(w.id);
          replacements.add(ReplacementNote(
            replacedWordId: w.id,
            replacementWordId: easier.id,
            reason:
                'Your child heard "${w.en}" on ${silentDays[w.id]!.length} different days without trying it, which is completely normal. We are resting it for now and repeating the more familiar "${easier.en}" instead. "${w.en}" will come back later.',
          ));
        }
      }
    }

    // ---- Rule: lagging language gets no new words ----
    final attemptsByLang = <String, int>{for (final l in languages) l: 0};
    for (final e in lastWeek) {
      if (e.type == 'attempt' && e.quality != 'none' && e.language != null) {
        attemptsByLang[e.language!] = (attemptsByLang[e.language!] ?? 0) + 1;
      }
    }
    String? laggingLanguage;
    if (attemptsByLang.values.any((v) => v > 0)) {
      final sorted = languages.toList()
        ..sort((a, b) => attemptsByLang[a]!.compareTo(attemptsByLang[b]!));
      final lowest = sorted.first;
      final others = sorted.skip(1).toList();
      if (others.every((l) => attemptsByLang[l]! > attemptsByLang[lowest]!)) {
        laggingLanguage = lowest;
      }
    }

    // ---- Priority buckets ----
    bool isActive(String id) => !replacedIds.contains(id);

    // P1: heard last week but no attempts (or only no-responses).
    final p1 = activeWords
        .where((w) =>
            isActive(w.id) &&
            (heardDays[w.id]?.isNotEmpty ?? false) &&
            (attempts[w.id] ?? 0) == 0)
        .map((w) => w.id)
        .toList();

    // P2: not heard for 4+ days (but heard at some point).
    final p2 = activeWords
        .where((w) =>
            isActive(w.id) &&
            !p1.contains(w.id) &&
            lastHeard[w.id] != null &&
            now.difference(lastHeard[w.id]!).inDays >= staleAfterDays)
        .map((w) => w.id)
        .toList();

    // P3: brand-new words, never heard. Easiest first.
    final p3 = activeWords
        .where((w) => isActive(w.id) && lastHeard[w.id] == null)
        .toList()
      ..sort((a, b) => b.familiarity.compareTo(a.familiarity));
    final newWordIds = p3.map((w) => w.id).toList();

    // Comfort words: attempted recently, great for confidence and repetition.
    final comfort = activeWords
        .where((w) =>
            isActive(w.id) &&
            (attempts[w.id] ?? 0) > 0 &&
            !p1.contains(w.id) &&
            !p2.contains(w.id))
        .map((w) => w.id)
        .toList()
      ..sort((a, b) => (attempts[b] ?? 0).compareTo(attempts[a] ?? 0));

    // ---- Build 7 day plans (2 activities/day, 3-5 pictures, <2 min each) ----
    final days = <DayPlan>[];
    var newWordCursor = 0;
    final repeatQueue = <String>[...p1, ...p2, ...comfort];
    if (repeatQueue.isEmpty) {
      repeatQueue.addAll(activeWords
          .where((w) => isActive(w.id))
          .take(6)
          .map((w) => w.id));
    }
    var repeatCursor = 0;
    // Returns the next repeat word not already in [exclude], or null when
    // the queue has no more distinct words to offer.
    String? takeRepeat(Set<String> exclude) {
      for (var tries = 0; tries < repeatQueue.length; tries++) {
        final id = repeatQueue[repeatCursor % repeatQueue.length];
        repeatCursor++;
        if (!exclude.contains(id)) return id;
      }
      return null;
    }

    for (var d = 0; d < 7; d++) {
      final date = DateTime(now.year, now.month, now.day).add(Duration(days: d + 1));
      // Every word exists in all three languages, so when one language lags
      // we pause new-word introductions entirely and repeat familiar words,
      // steering extra invitations toward the lagging language instead.
      final todaysNew = <String>[];
      if (laggingLanguage == null) {
        while (todaysNew.length < maxNewWordsPerDay &&
            newWordCursor < newWordIds.length) {
          todaysNew.add(newWordIds[newWordCursor++]);
        }
      }

      final activities = <ActivitySpec>[];
      for (var a = 0; a < 2; a++) {
        final ids = <String>[];
        if (a == 0) ids.addAll(todaysNew); // introduce new words early in day
        while (ids.length < 4) {
          final next = takeRepeat(ids.toSet());
          if (next == null) break;
          ids.add(next);
        }
        // With a very small vocabulary, pad from any remaining active words
        // so the activity still shows enough pictures where possible.
        if (ids.length < 3) {
          for (final w in activeWords) {
            if (ids.length >= 3) break;
            if (isActive(w.id) && !ids.contains(w.id)) ids.add(w.id);
          }
        }
        activities.add(ActivitySpec(
          wordIds: ids.take(5).toList(),
          note: a == 0 && todaysNew.isNotEmpty
              ? 'Introduces ${todaysNew.length} new word(s). Keep it playful and under two minutes.'
              : 'Familiar repetition. Keep it playful and under two minutes.',
        ));
      }
      days.add(DayPlan(
        dateIso: _dayKey(date),
        activities: activities,
        newWordIds: todaysNew,
      ));
    }

    // ---- Dinner words: four useful words for tonight ----
    final dinnerCandidates = <String>[
      ...p1,
      ...p2,
      ...comfort,
      ...activeWords.where((w) => isActive(w.id)).map((w) => w.id),
    ];
    final seen = <String>{};
    final dinnerIds =
        dinnerCandidates.where((id) => seen.add(id)).take(4).toList();
    const moments = [
      'as you all sit down at the table',
      'when you serve the main dish',
      'when you offer your child a drink',
      'when you clear the plates together',
    ];
    final dinnerWords = <DinnerWord>[];
    for (var i = 0; i < dinnerIds.length; i++) {
      final lang = laggingLanguage ??
          languages[i % languages.length];
      dinnerWords.add(DinnerWord(
        wordId: dinnerIds[i],
        language: lang,
        moment: moments[i % moments.length],
        ifNoResponse:
            'Smile, say the word once more warmly, and carry on with dinner. No pressure and no correcting — hearing it from you is the win.',
      ));
    }

    // ---- Parent notes ----
    final notes = <String>[];
    for (final entry in tapMsPerWordDay.entries) {
      if (entry.value > tooEasyThresholdMs) {
        final wordId = entry.key.split('|').first;
        final w = wordById[wordId];
        if (w != null &&
            (noResponses[wordId] ?? 0) == 0 &&
            !notes.any((n) => n.contains('"${w.en}"'))) {
          notes.add(
              'Your child spent over 90 seconds happily tapping "${w.en}" with no difficulty — this material may be too easy. Consider swapping in a less familiar word.');
        }
      }
    }
    if (laggingLanguage != null) {
      notes.add(
          '${_langName(laggingLanguage)} received fewer attempts than the other two languages this week, so no new words are being added anywhere this week — we are slowing down and repeating familiar words, with extra gentle invitations in ${_langName(laggingLanguage)}.');
    }
    if (focusLanguage != null) {
      notes.add(
          'You chose to encourage ${languageNames[focusLanguage] ?? focusLanguage}: '
          'every tap still plays all three languages, but the "Can you say…?" '
          'invitations come in ${languageNames[focusLanguage] ?? focusLanguage} more often. '
          'Understanding a language before speaking it is completely normal — '
          'keep it playful and never require an answer.');
    }

    // ---- One-sentence engagement verdict, comparing to the week before ----
    final engagementSentence = _engagementSentence();

    // ---- Voice-comparison experiment results ----
    final voiceStats = _voiceStats();
    final voiceSentence = _voiceSentence(voiceStats);

    final repeated = repeatQueue.toSet().difference(replacedIds).toList();
    return WeeklyPlan(
      generatedAtMs: now.millisecondsSinceEpoch,
      days: days,
      dinnerWords: dinnerWords,
      replacements: replacements,
      addedWordIds: days.expand((d) => d.newWordIds).toSet().toList(),
      repeatedWordIds: repeated,
      notes: notes,
      engagementSentence: engagementSentence,
      laggingLanguage: laggingLanguage,
      voiceStats: voiceStats,
      voiceSentence: voiceSentence,
    );
  }

  /// Attempts per voice source over the last 7 days. An "invitation" is any
  /// attempt event carrying a voice source (including no-responses); a
  /// "response" is one where the child vocalized.
  List<VoiceSourceStat> _voiceStats() {
    final invitations = <String, int>{};
    final responses = <String, int>{};
    for (final e in _lastWeek) {
      if (e.type != 'attempt' || e.voiceSource == null) continue;
      invitations[e.voiceSource!] = (invitations[e.voiceSource!] ?? 0) + 1;
      if (e.quality != 'none') {
        responses[e.voiceSource!] = (responses[e.voiceSource!] ?? 0) + 1;
      }
    }
    final stats = invitations.keys
        .map((s) => VoiceSourceStat(
              source: s,
              invitations: invitations[s]!,
              responses: responses[s] ?? 0,
            ))
        .toList()
      ..sort((a, b) => b.responseRate.compareTo(a.responseRate));
    return stats;
  }

  String _voiceLabel(String source) =>
      voiceLabels[source] ?? (source == 'device' ? 'the computer voice' : source);

  /// A careful, non-overclaiming comparison. With toddlers, a small number
  /// of sessions proves nothing — so below the minimum sample we say so.
  String _voiceSentence(List<VoiceSourceStat> stats) {
    if (stats.isEmpty) return '';
    final withEnough =
        stats.where((s) => s.invitations >= minInvitationsPerVoice).toList();
    if (withEnough.length < 2) {
      return 'The voice comparison needs more play time before it can say '
          'anything meaningful — keep the experiment on for another week.';
    }
    final best = withEnough.first;
    final rest = withEnough.skip(1);
    final clearlyBetter =
        rest.every((s) => best.responseRate >= s.responseRate + 0.2);
    if (!clearlyBetter) {
      return 'So far your child responds similarly to all the voices tried — '
          'no clear favorite yet.';
    }
    return 'So far your child responds most often when ${_voiceLabel(best.source)} '
        'says the word (${best.responses} of ${best.invitations} invitations) — '
        'a fun signal, not a scientific finding.';
  }

  String _engagementSentence() {
    final thisWeek = <String, int>{for (final l in languages) l: 0};
    final lastWeekCounts = <String, int>{for (final l in languages) l: 0};
    for (final e in _lastWeek) {
      if (e.type == 'attempt' && e.quality != 'none' && e.language != null) {
        thisWeek[e.language!] = (thisWeek[e.language!] ?? 0) + 1;
      }
    }
    for (final e in _previousWeek) {
      if (e.type == 'attempt' && e.quality != 'none' && e.language != null) {
        lastWeekCounts[e.language!] = (lastWeekCounts[e.language!] ?? 0) + 1;
      }
    }
    final declining = <String>[];
    for (final l in languages) {
      final before = lastWeekCounts[l] ?? 0;
      final after = thisWeek[l] ?? 0;
      if (before >= 3 && after < before * 0.6) declining.add(_langName(l));
    }
    if (declining.isEmpty) {
      return 'No language appears to be declining in engagement compared with the previous week.';
    }
    return '${declining.join(' and ')} appears to be declining in engagement compared with the previous week.';
  }

  static String _dayKey(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  static String _langName(String? code) {
    switch (code) {
      case 'en':
        return 'English';
      case 'ro':
        return 'Romanian';
      case 'es':
        return 'Spanish';
    }
    return code ?? '';
  }
}
