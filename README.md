# Tiny Talker

A voice-first trilingual word game for a 2-year-old, in **English, Romanian and Spanish**.
Built with Flutter for iPhone and Android (including Amazon Fire tablets).

## What the child experiences

- 3–5 large pictures per activity. No text, typing, menus or scores — ever.
- Tap a picture → hear the word in all three languages, with a short pause
  between each, spoken slowly and clearly.
- Once per activity, a gentle voice invites the child to repeat one word.
  Every vocalization is praised. There is no "wrong". If the child doesn't
  answer, the word plays once more, their attention is praised, and the
  activity moves on.
- Activities auto-end in under two minutes; total daily play is capped at
  six minutes. Between sessions a sleeping moon appears.

## What parents get (behind the child lock)

Hold the faint corner button for **three seconds**, then answer a
multiplication question.

- **This week** — the weekly lesson plan, rebuilt from the last seven days:
  - Priority 1: words heard but not attempted last week
  - Priority 2: words not heard for four or more days
  - Priority 3: new words, never more than two per day
  - Words silent on three different days are temporarily replaced with an
    easier familiar word, with a plain-language explanation.
  - If one language lags in attempts, no new words are added; familiar words
    are repeated instead.
  - Four dinner words with exactly when to say each, and what to do if the
    child doesn't respond.
  - One final sentence on whether any language is declining in engagement.
- **Words** — the 30 active words with all translations; replace any word
  from a built-in catalog or with your own; attach photos from your home;
  record family voices per word and language.
- **History** — the private activity log (taps, attempts, languages,
  no-responses, time per word). Export or delete at any time.
- **Settings** — regional Spanish (Spain / Mexico / US-Latino), caregiver
  names, voice mode, language order, three independent volume sliders
  (speech / praise / effects), and a prominent microphone pause switch.

## Privacy and safety

- Fully offline. No account, no cloud, no ads, no external links, no
  in-app purchases. The Android build requests no internet permission.
- Recordings, photos, and history live only on the device.
- The microphone is used solely to notice that the child vocalized after an
  invitation (volume level only — pronunciation is never judged), and the
  temporary capture is deleted immediately. When unsure, the app records
  "attempt detected", never "missed".
- The app makes no developmental claims and is presented to parents as a
  tool supporting interaction — not a replacement for conversation, play,
  or professional advice.

## Translation review

Romanian and Spanish word forms are standard dictionary forms, with
regional Spanish variants (coche/carro, zumo/jugo, plátano/banana) applied
consistently per the family's setup choice. **Please have a fluent speaker
review the list** in `lib/data/starter_words.dart` (also shown in the
parent area). Any word can be corrected in-app via
"Replace with my own word".

## Building

```bash
flutter pub get
flutter test          # verifies every lesson-plan rule
flutter build ios     # iPhone (requires macOS + Xcode)
flutter build apk     # Android / Amazon Fire (sideload or Amazon Appstore)
```

Fire tablets note: Fire OS may lack a built-in Romanian text-to-speech
voice. The app prefers family recordings wherever they exist, so recording
the Romanian words (a few minutes in Parent area → Words) guarantees full
coverage on Fire devices.
