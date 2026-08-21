/// A single learnable object with its name in all three languages.
///
/// Spanish regional forms: [es] is the base (Spain) form. When a regional
/// variant differs, [esVariants] holds overrides keyed by the variant id
/// ('mexico', 'usLatino'). The family's chosen variant is applied
/// consistently everywhere the word is shown or spoken.
class WordEntry {
  const WordEntry({
    required this.id,
    required this.emoji,
    required this.en,
    required this.ro,
    required this.es,
    this.esVariants = const {},
    this.familiarity = 2,
    this.isCaregiver = false,
    this.isCustom = false,
  });

  final String id;
  final String emoji;
  final String en;
  final String ro;
  final String es;
  final Map<String, String> esVariants;

  /// 1 = harder / less common, 3 = extremely familiar everyday object.
  /// Used when the planner needs to swap in an easier word.
  final int familiarity;

  /// True for the "Mommy" / "Daddy" entries, whose spoken form is whatever
  /// the child actually calls that caregiver (set during parent setup).
  final bool isCaregiver;

  final bool isCustom;

  String esFor(String variant) => esVariants[variant] ?? es;

  /// The word in the given language code ('en' | 'ro' | 'es').
  String textFor(String lang, {String spanishVariant = 'spain'}) {
    switch (lang) {
      case 'en':
        return en;
      case 'ro':
        return ro;
      case 'es':
        return esFor(spanishVariant);
      default:
        return en;
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'emoji': emoji,
        'en': en,
        'ro': ro,
        'es': es,
        'esVariants': esVariants,
        'familiarity': familiarity,
        'isCaregiver': isCaregiver,
        'isCustom': isCustom,
      };

  factory WordEntry.fromJson(Map<String, dynamic> json) => WordEntry(
        id: json['id'] as String,
        emoji: json['emoji'] as String,
        en: json['en'] as String,
        ro: json['ro'] as String,
        es: json['es'] as String,
        esVariants: Map<String, String>.from(json['esVariants'] as Map? ?? {}),
        familiarity: json['familiarity'] as int? ?? 2,
        isCaregiver: json['isCaregiver'] as bool? ?? false,
        isCustom: json['isCustom'] as bool? ?? false,
      );
}
