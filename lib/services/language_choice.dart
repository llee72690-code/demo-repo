import 'dart:math';

/// How often the focus language is chosen for a "Can you say…?" invitation.
/// Strong enough to matter, gentle enough that the other languages still get
/// regular speaking practice too.
const double focusLanguageShare = 0.6;

/// Pick the language for a repetition invitation. With no focus language the
/// choice is uniform. With one, that language gets [focusLanguageShare] of
/// invitations and the rest are spread evenly across the others.
String pickInvitationLanguage(
    List<String> languages, String? focus, Random random) {
  if (focus != null && languages.contains(focus)) {
    if (random.nextDouble() < focusLanguageShare) return focus;
    final others = languages.where((l) => l != focus).toList();
    if (others.isNotEmpty) return others[random.nextInt(others.length)];
  }
  return languages[random.nextInt(languages.length)];
}
