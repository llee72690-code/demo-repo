import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../models/events.dart';
import '../../models/settings.dart';
import '../../models/word.dart';
import '../../services/attempt_listener.dart';
import '../../services/audio_service.dart';
import '../../services/language_choice.dart';
import '../../services/store.dart';
import '../parent/parent_gate.dart';

/// The child's entire world: 3–5 large pictures, sound, and praise.
/// No text, no menus, no scores, nothing to read, nothing to get wrong.
class ChildHomeScreen extends StatefulWidget {
  const ChildHomeScreen({super.key, required this.store});
  final Store store;

  @override
  State<ChildHomeScreen> createState() => _ChildHomeScreenState();
}

class _ChildHomeScreenState extends State<ChildHomeScreen> {
  static const sessionLimit = Duration(seconds: 110); // under two minutes
  static const dailyLimitSeconds = 6 * 60; // under six minutes per day

  late final AudioService _audio = AudioService(widget.store);
  late final AttemptListener _listener = AttemptListener(widget.store);

  final _random = Random();
  late String _sessionId;
  String _sessionVoice = 'any';
  List<WordEntry> _sessionWords = [];
  final Set<String> _tappedIds = {};
  bool _busy = false;
  bool _sessionOver = false;
  bool _dailyDone = false;
  bool _invitationGiven = false;
  DateTime? _sessionStart;
  Timer? _sessionTimer;
  String? _glowingWordId;

  @override
  void initState() {
    super.initState();
    _startSession();
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _audio.stop();
    _listener.dispose();
    super.dispose();
  }

  void _startSession() {
    final now = DateTime.now();
    if (widget.store.secondsUsedToday(now) >= dailyLimitSeconds) {
      setState(() => _dailyDone = true);
      _audio.playChime(goodbye: true);
      return;
    }
    _sessionId = 's${now.millisecondsSinceEpoch}';
    _sessionStart = now;
    _sessionVoice = _pickSessionVoice();
    _sessionWords = _pickSessionWords(now);
    _tappedIds.clear();
    _invitationGiven = false;
    _sessionOver = false;
    _sessionTimer = Timer(sessionLimit, _endSession);
    setState(() {});
    _audio.playChime();
  }

  /// Today's 3–5 pictures come from the weekly plan when one exists;
  /// otherwise a gentle default of familiar words.
  List<WordEntry> _pickSessionWords(DateTime now) {
    final active = widget.store.activeWords;
    final plan = widget.store.currentPlan;
    if (plan != null) {
      final today =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      for (final day in plan.days) {
        if (day.dateIso == today && day.activities.isNotEmpty) {
          // Alternate between the day's activities across sessions.
          final idx = widget.store.secondsUsedToday(now) > 120 ? 1 : 0;
          final spec = day.activities[min(idx, day.activities.length - 1)];
          final words = spec.wordIds
              .map((id) => active.where((w) => w.id == id).firstOrNull)
              .whereType<WordEntry>()
              .toList();
          if (words.length >= 3) return words;
        }
      }
    }
    final sorted = [...active]
      ..sort((a, b) => b.familiarity.compareTo(a.familiarity));
    final pool = sorted.take(10).toList()..shuffle(_random);
    return pool.take(4).toList();
  }

  /// Voice-comparison experiment: rotate which voice leads each session so
  /// the weekly report can compare responses per voice. To the child every
  /// session looks identical — this is play, never a test.
  String _pickSessionVoice() {
    if (!widget.store.settings.voiceExperimentEnabled) return 'any';
    final candidates = <String>[
      ...widget.store.profilesWithRecordings(),
      'device',
      'playful',
    ];
    final sessionCount =
        widget.store.events.where((e) => e.type == 'session_end').length;
    return candidates[sessionCount % candidates.length];
  }

  List<String> _languageOrder() {
    final base = widget.store.settings.languageOrder;
    if (widget.store.settings.orderMode == LanguageOrderMode.fixed) return base;
    final rotated = [...base];
    final shift = _sessionId.hashCode.abs() % base.length;
    return [...rotated.skip(shift), ...rotated.take(shift)];
  }

  Future<void> _onWordTap(WordEntry word) async {
    if (_busy || _sessionOver) return;
    setState(() {
      _busy = true;
      _glowingWordId = word.id;
    });
    final tapStart = DateTime.now();
    await _audio.playAllLanguages(word, _languageOrder(),
        profile: _sessionVoice);
    _tappedIds.add(word.id);
    await widget.store.logEvent(ActivityEvent(
      timestampMs: tapStart.millisecondsSinceEpoch,
      type: 'tap',
      wordId: word.id,
      sessionId: _sessionId,
      durationMs: DateTime.now().difference(tapStart).inMilliseconds,
    ));
    setState(() {
      _busy = false;
      _glowingWordId = null;
    });

    // Once per session, after the pictures have been heard, gently invite
    // the child to repeat one word.
    if (!_invitationGiven && _tappedIds.length >= min(2, _sessionWords.length)) {
      _invitationGiven = true;
      await _inviteRepeat(word);
    }
    if (_tappedIds.length >= _sessionWords.length && _invitationGiven) {
      _endSession();
    }
  }

  Future<void> _inviteRepeat(WordEntry word) async {
    if (_sessionOver) return;
    setState(() => _busy = true);
    final lang = pickInvitationLanguage(
        _languageOrder(), widget.store.settings.focusLanguage, _random);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    // Play the word once more in the session's voice right before the
    // invitation, so the attempt is genuinely attributable to that voice.
    final usedVoice = await _audio.playWord(word, lang, profile: _sessionVoice);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    await _audio.speakInvitation(word, lang, profile: _sessionVoice);

    final result = await _listener.listen();
    if (result != null) {
      await widget.store.logEvent(ActivityEvent(
        timestampMs: DateTime.now().millisecondsSinceEpoch,
        type: 'attempt',
        wordId: word.id,
        language: lang,
        quality: result,
        sessionId: _sessionId,
        voiceSource:
            widget.store.settings.voiceExperimentEnabled ? usedVoice : null,
      ));
    }
    if (result == 'none' || result == null) {
      // Never force a response: play the word once more, praise the child's
      // attention, and move on.
      await _audio.playWord(word, lang, profile: _sessionVoice);
      await _audio.speakPraise(lang, forListening: true, profile: _sessionVoice);
    } else {
      // Every attempt is praised. Approximate toddler pronunciation is
      // always treated as a success.
      await _audio.speakPraise(lang, profile: _sessionVoice);
      await _audio.playChime();
    }
    setState(() => _busy = false);
  }

  Future<void> _endSession() async {
    if (_sessionOver || _dailyDone) return;
    _sessionTimer?.cancel();
    _sessionOver = true;
    final start = _sessionStart;
    if (start != null) {
      await widget.store.logEvent(ActivityEvent(
        timestampMs: DateTime.now().millisecondsSinceEpoch,
        type: 'session_end',
        sessionId: _sessionId,
        durationMs: DateTime.now().difference(start).inMilliseconds,
      ));
    }
    await _audio.playChime(goodbye: true);
    if (mounted) setState(() {});
  }

  void _openParentGate() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ParentGateScreen(store: widget.store),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF3D6), Color(0xFFD6F0FF)],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: _dailyDone
                    ? const _RestScreen(emoji: '🌙')
                    : _sessionOver
                        ? _RestScreen(
                            emoji: '💤',
                            onTap: () {
                              // A gentle pause between sessions; tapping the
                              // moon starts a fresh short activity if the
                              // daily allowance permits.
                              _startSession();
                            },
                          )
                        : _buildGrid(),
              ),
              // Small, quiet corner button for grown-ups: hold to open.
              Positioned(
                right: 8,
                bottom: 8,
                child: _ParentCornerButton(onUnlocked: _openParentGate),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGrid() {
    final words = _sessionWords;
    return LayoutBuilder(builder: (context, constraints) {
      // Fit every picture on screen with no scrolling, whatever the
      // device shape (phone portrait, Fire tablet landscape, ...).
      final landscape = constraints.maxWidth > constraints.maxHeight;
      final columns = landscape
          ? (words.length / 2).ceil().clamp(2, 3)
          : (words.length <= 4 ? 2 : 3);
      final rows = (words.length / columns).ceil();
      final ratio = ((constraints.maxWidth - 32) / columns) /
          ((constraints.maxHeight - 32) / rows);
      return Padding(
        padding: const EdgeInsets.all(16),
        child: GridView.count(
          crossAxisCount: columns,
          childAspectRatio: ratio.clamp(0.5, 2.5),
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final word in words)
              _WordCard(
                word: word,
                photoPath: widget.store.photoFor(word.id),
                glowing: _glowingWordId == word.id,
                dimmed: _busy && _glowingWordId != word.id,
                onTap: () => _onWordTap(word),
              ),
          ],
        ),
      );
    });
  }
}

class _WordCard extends StatelessWidget {
  const _WordCard({
    required this.word,
    required this.onTap,
    this.photoPath,
    this.glowing = false,
    this.dimmed = false,
  });

  final WordEntry word;
  final VoidCallback onTap;
  final String? photoPath;
  final bool glowing;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      // Minimal animation: a soft grow while the word is being spoken.
      scale: glowing ? 1.06 : 1.0,
      duration: const Duration(milliseconds: 300),
      child: AnimatedOpacity(
        opacity: dimmed ? 0.55 : 1.0,
        duration: const Duration(milliseconds: 300),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(32),
          elevation: glowing ? 10 : 4,
          child: InkWell(
            borderRadius: BorderRadius.circular(32),
            onTap: onTap,
            child: Center(
              child: photoPath != null && File(photoPath!).existsSync()
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Image.file(
                        File(photoPath!),
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                      ),
                    )
                  : FittedBox(
                      fit: BoxFit.contain,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(word.emoji,
                            style: const TextStyle(fontSize: 96)),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Calm full-screen resting view. A sleeping moon means "all done for now".
class _RestScreen extends StatelessWidget {
  const _RestScreen({required this.emoji, this.onTap});
  final String emoji;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Center(
        child: Text(emoji, style: const TextStyle(fontSize: 140)),
      ),
    );
  }
}

/// The child lock: a small translucent star that must be *held for three
/// seconds* before the math gate even appears. Toddlers tap; they don't hold.
class _ParentCornerButton extends StatefulWidget {
  const _ParentCornerButton({required this.onUnlocked});
  final VoidCallback onUnlocked;

  @override
  State<_ParentCornerButton> createState() => _ParentCornerButtonState();
}

class _ParentCornerButtonState extends State<_ParentCornerButton>
    with SingleTickerProviderStateMixin {
  // The 3-second hold doubles as progress feedback for the parent: a thin
  // ring fills while holding, so a grown-up knows it is working and does not
  // give up. It only appears mid-hold, staying boring for the child.
  late final AnimationController _progress =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            _progress.reset();
            widget.onUnlocked();
          }
        });
  Offset? _downPosition;

  void _startHold(Offset position) {
    _downPosition = position;
    _progress.forward(from: 0);
  }

  void _cancelHold() {
    _downPosition = null;
    _progress.reset();
  }

  // A real finger held still for three seconds always jitters a little, so
  // only a real slide-away (beyond this slop radius) cancels the hold.
  void _maybeCancelOnMove(Offset position) {
    final down = _downPosition;
    if (down != null && (position - down).distance > 24) _cancelHold();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Raw pointer events (not tap gestures) so any release or slide-away
    // reliably cancels the hold — a toddler's quick taps can never open it.
    return Listener(
      onPointerDown: (e) => _startHold(e.position),
      onPointerUp: (_) => _cancelHold(),
      onPointerCancel: (_) => _cancelHold(),
      onPointerMove: (e) => _maybeCancelOnMove(e.position),
      child: AnimatedBuilder(
        animation: _progress,
        builder: (context, _) {
          final holding = _progress.value > 0;
          return Opacity(
            opacity: holding ? 0.85 : 0.25,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (holding)
                    CircularProgressIndicator(
                        value: _progress.value,
                        strokeWidth: 3,
                        color: Colors.black45),
                  const Icon(Icons.settings,
                      size: 22, color: Colors.black54),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
