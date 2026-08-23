import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:tiny_talker/models/events.dart';
import 'package:tiny_talker/models/word.dart';
import 'package:tiny_talker/services/language_choice.dart';
import 'package:tiny_talker/services/planner.dart';

// Tests for every weekly-plan rule in the family's specification.

WordEntry word(String id, {int familiarity = 2}) => WordEntry(
    id: id, emoji: '⭐', en: id, ro: 'ro-$id', es: 'es-$id', familiarity: familiarity);

ActivityEvent tap(String wordId, DateTime t, {int durationMs = 8000}) =>
    ActivityEvent(
        timestampMs: t.millisecondsSinceEpoch,
        type: 'tap',
        wordId: wordId,
        durationMs: durationMs);

ActivityEvent attempt(String wordId, DateTime t,
        {String quality = 'detected',
        String language = 'en',
        String? voice}) =>
    ActivityEvent(
        timestampMs: t.millisecondsSinceEpoch,
        type: 'attempt',
        wordId: wordId,
        language: language,
        quality: quality,
        voiceSource: voice);

void main() {
  final now = DateTime(2026, 8, 21, 12);
  DateTime daysAgo(int d, [int hour = 10]) =>
      DateTime(2026, 8, 21 - d, hour);

  group('priority rules', () {
    test('heard-but-unattempted words are scheduled before anything else', () {
      final words = [word('quiet'), word('chatty'), word('fresh')];
      final events = [
        // 'quiet' heard twice, never attempted.
        tap('quiet', daysAgo(2)),
        tap('quiet', daysAgo(1)),
        // 'chatty' heard and attempted.
        tap('chatty', daysAgo(1)),
        attempt('chatty', daysAgo(1), quality: 'clear'),
      ];
      final plan = WeeklyPlanner(
              activeWords: words, allEvents: events, now: now)
          .build();
      final firstActivity = plan.days.first.activities.first;
      expect(firstActivity.wordIds, contains('quiet'));
    });

    test('words unheard for 4+ days come back into rotation', () {
      final words = [word('stale'), word('recent')];
      final events = [
        tap('stale', daysAgo(6)),
        attempt('stale', daysAgo(6), quality: 'clear'),
        tap('recent', daysAgo(1)),
        attempt('recent', daysAgo(1), quality: 'clear'),
      ];
      final plan =
          WeeklyPlanner(activeWords: words, allEvents: events, now: now)
              .build();
      final allScheduled =
          plan.days.expand((d) => d.activities).expand((a) => a.wordIds);
      expect(allScheduled, contains('stale'));
    });

    test('never more than two new words per day', () {
      final words = [
        word('known'),
        for (var i = 0; i < 10; i++) word('new$i'),
      ];
      final events = [
        tap('known', daysAgo(1)),
        attempt('known', daysAgo(1), quality: 'clear'),
      ];
      final plan =
          WeeklyPlanner(activeWords: words, allEvents: events, now: now)
              .build();
      for (final day in plan.days) {
        expect(day.newWordIds.length, lessThanOrEqualTo(2),
            reason: 'day ${day.dateIso} has too many new words');
      }
    });

    test('every activity has 3 to 5 pictures', () {
      final words = [for (var i = 0; i < 12; i++) word('w$i')];
      final events = [
        tap('w0', daysAgo(1)),
        attempt('w0', daysAgo(1), quality: 'clear'),
      ];
      final plan =
          WeeklyPlanner(activeWords: words, allEvents: events, now: now)
              .build();
      for (final day in plan.days) {
        for (final activity in day.activities) {
          expect(activity.wordIds.length, inInclusiveRange(3, 5));
        }
      }
    });
  });

  group('replacement rule', () {
    test(
        'a word silent on 3 different days is replaced by an easier word, with an explanation',
        () {
      final words = [word('hard', familiarity: 1), word('easy', familiarity: 3)];
      final events = [
        // 'hard' heard on three different days, never attempted.
        tap('hard', daysAgo(5)),
        tap('hard', daysAgo(3)),
        tap('hard', daysAgo(1)),
        // 'easy' is a confident favourite.
        tap('easy', daysAgo(2)),
        attempt('easy', daysAgo(2), quality: 'clear'),
      ];
      final plan =
          WeeklyPlanner(activeWords: words, allEvents: events, now: now)
              .build();
      expect(plan.replacements, hasLength(1));
      expect(plan.replacements.first.replacedWordId, 'hard');
      expect(plan.replacements.first.replacementWordId, 'easy');
      expect(plan.replacements.first.reason, isNotEmpty);
      // The replaced word is rested: not scheduled anywhere this week.
      final scheduled =
          plan.days.expand((d) => d.activities).expand((a) => a.wordIds);
      expect(scheduled, isNot(contains('hard')));
    });

    test('two silent days is NOT enough to replace (normal toddler behaviour)',
        () {
      final words = [word('slow'), word('easy', familiarity: 3)];
      final events = [
        tap('slow', daysAgo(3)),
        tap('slow', daysAgo(1)),
        tap('easy', daysAgo(2)),
        attempt('easy', daysAgo(2), quality: 'clear'),
      ];
      final plan =
          WeeklyPlanner(activeWords: words, allEvents: events, now: now)
              .build();
      expect(plan.replacements, isEmpty);
    });
  });

  group('language balance rule', () {
    test('a lagging language stops new-word introductions', () {
      final words = [
        word('a'),
        word('b'),
        word('brandnew1'),
        word('brandnew2'),
      ];
      final events = [
        tap('a', daysAgo(3)),
        tap('b', daysAgo(2)),
        // English and Romanian get attempts; Spanish gets none.
        attempt('a', daysAgo(3), language: 'en', quality: 'clear'),
        attempt('a', daysAgo(2), language: 'en', quality: 'clear'),
        attempt('b', daysAgo(2), language: 'ro', quality: 'detected'),
        attempt('b', daysAgo(1), language: 'ro', quality: 'clear'),
      ];
      final plan =
          WeeklyPlanner(activeWords: words, allEvents: events, now: now)
              .build();
      expect(plan.laggingLanguage, 'es');
      expect(plan.addedWordIds, isEmpty,
          reason: 'no new words while a language lags');
      expect(plan.notes.join(' '), contains('Spanish'));
    });

    test('balanced languages allow new words', () {
      final words = [word('a'), word('brandnew')];
      final events = [
        tap('a', daysAgo(2)),
        attempt('a', daysAgo(2), language: 'en', quality: 'clear'),
        attempt('a', daysAgo(2), language: 'ro', quality: 'clear'),
        attempt('a', daysAgo(1), language: 'es', quality: 'detected'),
      ];
      final plan =
          WeeklyPlanner(activeWords: words, allEvents: events, now: now)
              .build();
      expect(plan.laggingLanguage, isNull);
      expect(plan.addedWordIds, contains('brandnew'));
    });
  });

  group('safety and tone rules', () {
    test('"no response" is never counted as an attempt', () {
      final words = [word('a')];
      final events = [
        tap('a', daysAgo(1)),
        attempt('a', daysAgo(1), quality: 'none'),
      ];
      final plan =
          WeeklyPlanner(activeWords: words, allEvents: events, now: now)
              .build();
      // Word was heard but has zero attempts -> it is priority 1.
      expect(plan.days.first.activities.first.wordIds, contains('a'));
      // And a lone 'none' never triggers a lagging-language conclusion.
      expect(plan.laggingLanguage, isNull);
    });

    test('over 90 seconds of easy tapping produces a "may be too easy" note',
        () {
      final words = [word('fav', familiarity: 3)];
      final events = [
        tap('fav', daysAgo(1, 9), durationMs: 50000),
        tap('fav', daysAgo(1, 10), durationMs: 50000),
        attempt('fav', daysAgo(1), quality: 'clear'),
      ];
      final plan =
          WeeklyPlanner(activeWords: words, allEvents: events, now: now)
              .build();
      expect(plan.notes.join(' '), contains('too easy'));
    });

    test('exactly four dinner words with a moment and no-response guidance',
        () {
      final words = [for (var i = 0; i < 8; i++) word('w$i')];
      final events = [
        for (var i = 0; i < 8; i++) tap('w$i', daysAgo(1 + i % 3)),
      ];
      final plan =
          WeeklyPlanner(activeWords: words, allEvents: events, now: now)
              .build();
      expect(plan.dinnerWords, hasLength(4));
      for (final d in plan.dinnerWords) {
        expect(d.moment, isNotEmpty);
        expect(d.ifNoResponse.toLowerCase(), contains('no pressure'));
      }
    });

    test('engagement sentence flags a genuinely declining language', () {
      final words = [word('a')];
      final events = [
        // Previous week: lots of Spanish attempts.
        for (var i = 0; i < 6; i++)
          attempt('a', daysAgo(9, 9 + i), language: 'es', quality: 'clear'),
        // This week: almost none.
        attempt('a', daysAgo(1), language: 'es', quality: 'clear'),
        tap('a', daysAgo(1)),
      ];
      final plan =
          WeeklyPlanner(activeWords: words, allEvents: events, now: now)
              .build();
      expect(plan.engagementSentence, contains('Spanish'));
      expect(plan.engagementSentence, contains('declining'));
    });

    test('engagement sentence is calm when nothing is declining', () {
      final words = [word('a')];
      final events = [
        attempt('a', daysAgo(1), language: 'en', quality: 'clear'),
        tap('a', daysAgo(1)),
      ];
      final plan =
          WeeklyPlanner(activeWords: words, allEvents: events, now: now)
              .build();
      expect(plan.engagementSentence,
          contains('No language appears to be declining'));
    });

    test('plan covers exactly seven days', () {
      final plan = WeeklyPlanner(
          activeWords: [word('a', familiarity: 3)],
          allEvents: [tap('a', daysAgo(1))],
          now: now).build();
      expect(plan.days, hasLength(7));
    });
  });

  group('focus language', () {
    test('invitations favour the focus language about 60% of the time', () {
      final random = Random(42);
      final counts = <String, int>{};
      for (var i = 0; i < 3000; i++) {
        final lang =
            pickInvitationLanguage(const ['en', 'ro', 'es'], 'ro', random);
        counts[lang] = (counts[lang] ?? 0) + 1;
      }
      expect(counts['ro']!, greaterThan(1650)); // ~60% of 3000
      expect(counts['ro']!, lessThan(1950));
      // The other languages still get real speaking practice.
      expect(counts['en']!, greaterThan(400));
      expect(counts['es']!, greaterThan(400));
    });

    test('without a focus the choice is roughly uniform', () {
      final random = Random(7);
      final counts = <String, int>{};
      for (var i = 0; i < 3000; i++) {
        final lang =
            pickInvitationLanguage(const ['en', 'ro', 'es'], null, random);
        counts[lang] = (counts[lang] ?? 0) + 1;
      }
      for (final lang in ['en', 'ro', 'es']) {
        expect(counts[lang]!, greaterThan(800));
        expect(counts[lang]!, lessThan(1200));
      }
    });

    test('weekly plan explains the focus language in plain words', () {
      final plan = WeeklyPlanner(
        activeWords: [word('a', familiarity: 3)],
        allEvents: [tap('a', daysAgo(1))],
        now: now,
        focusLanguage: 'ro',
      ).build();
      expect(plan.notes.join(' '), contains('Romanian'));
      expect(plan.notes.join(' '), contains('never require an answer'));
    });
  });

  group('voice comparison experiment', () {
    // Enough invitations per voice, with a clear winner: mom's voice gets
    // responses 6/6, the computer voice only 1/6.
    test('names the voice with the clearly best response, using its label',
        () {
      final words = [word('a')];
      final events = [
        tap('a', daysAgo(1)),
        for (var i = 0; i < 6; i++)
          attempt('a', daysAgo(1 + i % 5, 8 + i),
              quality: 'clear', voice: 'caregiver1'),
        for (var i = 0; i < 6; i++)
          attempt('a', daysAgo(1 + i % 5, 14 + i),
              quality: i == 0 ? 'detected' : 'none', voice: 'device'),
      ];
      final plan = WeeklyPlanner(
        activeWords: words,
        allEvents: events,
        now: now,
        voiceLabels: {'caregiver1': 'Mama', 'device': 'the computer voice'},
      ).build();
      expect(plan.voiceSentence, contains('Mama'));
      expect(plan.voiceSentence, contains('6 of 6'));
      // Honest framing: a fun signal, not a scientific claim.
      expect(plan.voiceSentence, contains('not a scientific finding'));
      expect(plan.voiceStats, hasLength(2));
      expect(plan.voiceStats.first.source, 'caregiver1');
    });

    test('says "no clear favorite" when voices perform similarly', () {
      final words = [word('a')];
      final events = [
        tap('a', daysAgo(1)),
        for (var i = 0; i < 5; i++)
          attempt('a', daysAgo(1 + i % 5, 8 + i),
              quality: 'clear', voice: 'caregiver1'),
        for (var i = 0; i < 5; i++)
          attempt('a', daysAgo(1 + i % 5, 14 + i),
              quality: 'clear', voice: 'device'),
      ];
      final plan =
          WeeklyPlanner(activeWords: words, allEvents: events, now: now)
              .build();
      expect(plan.voiceSentence, contains('no clear favorite'));
    });

    test('asks for more play time when the sample is too small', () {
      final words = [word('a')];
      final events = [
        tap('a', daysAgo(1)),
        attempt('a', daysAgo(1), quality: 'clear', voice: 'caregiver1'),
        attempt('a', daysAgo(2), quality: 'none', voice: 'device'),
      ];
      final plan =
          WeeklyPlanner(activeWords: words, allEvents: events, now: now)
              .build();
      expect(plan.voiceSentence, contains('needs more play time'));
    });

    test('the playful device voice competes and is reported by its label', () {
      final words = [word('a')];
      final events = [
        tap('a', daysAgo(1)),
        for (var i = 0; i < 6; i++)
          attempt('a', daysAgo(1 + i % 5, 8 + i),
              quality: 'clear', voice: 'playful'),
        for (var i = 0; i < 6; i++)
          attempt('a', daysAgo(1 + i % 5, 14 + i),
              quality: 'none', voice: 'device'),
      ];
      final plan = WeeklyPlanner(
        activeWords: words,
        allEvents: events,
        now: now,
        voiceLabels: {
          'playful': 'the playful voice',
          'device': 'the computer voice'
        },
      ).build();
      expect(plan.voiceSentence, contains('the playful voice'));
    });

    test('no voice section at all when the experiment is off (no voice data)',
        () {
      final words = [word('a')];
      final events = [
        tap('a', daysAgo(1)),
        attempt('a', daysAgo(1), quality: 'clear'), // no voiceSource
      ];
      final plan =
          WeeklyPlanner(activeWords: words, allEvents: events, now: now)
              .build();
      expect(plan.voiceSentence, isEmpty);
      expect(plan.voiceStats, isEmpty);
    });
  });
}
