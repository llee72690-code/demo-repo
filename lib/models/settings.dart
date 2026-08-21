import 'word.dart';

/// Which regional form of Spanish the family selected during setup.
/// Affects both the written word and the synthesized voice.
enum SpanishVariant { spain, mexico, usLatino }

/// Whether words are spoken with family recordings, device voices, or both
/// (family recording preferred, device voice as fallback).
enum VoiceMode { family, device, both }

/// Whether the three languages always play in the same order,
/// or the order rotates between sessions.
enum LanguageOrderMode { fixed, rotate }

const spanishVariantLabels = {
  SpanishVariant.spain: 'Spain (coche, zumo)',
  SpanishVariant.mexico: 'Mexico (carro, jugo)',
  SpanishVariant.usLatino: 'US / Latino (carro, jugo, banana)',
};

const spanishVariantTtsLocale = {
  SpanishVariant.spain: 'es-ES',
  SpanishVariant.mexico: 'es-MX',
  SpanishVariant.usLatino: 'es-US',
};

class AppSettings {
  AppSettings({
    this.setupComplete = false,
    this.spanishVariant = SpanishVariant.spain,
    this.caregiver1 = 'Mama',
    this.caregiver2 = 'Dada',
    this.voiceMode = VoiceMode.both,
    this.orderMode = LanguageOrderMode.fixed,
    List<String>? languageOrder,
    List<String>? activeWordIds,
    List<WordEntry>? customWords,
    Map<String, String>? photoOverrides,
    this.speechVolume = 1.0,
    this.praiseVolume = 0.9,
    this.effectsVolume = 0.7,
    this.micPaused = false,
  })  : languageOrder = languageOrder ?? ['en', 'ro', 'es'],
        activeWordIds = activeWordIds ?? [],
        customWords = customWords ?? [],
        photoOverrides = photoOverrides ?? {};

  bool setupComplete;
  SpanishVariant spanishVariant;

  /// What the child calls each caregiver; used as the spoken form of the
  /// Mommy/Daddy entries in every language.
  String caregiver1;
  String caregiver2;

  VoiceMode voiceMode;
  LanguageOrderMode orderMode;
  List<String> languageOrder;

  /// The ~30 words currently in play, in display order.
  List<String> activeWordIds;

  /// Parent-created words (with parent-supplied translations).
  List<WordEntry> customWords;

  /// wordId -> file path of a family photo replacing the built-in picture.
  Map<String, String> photoOverrides;

  double speechVolume;
  double praiseVolume;
  double effectsVolume;

  /// Prominent parent control: when true the microphone is never opened.
  bool micPaused;

  String get spanishVariantKey => spanishVariant.name;

  Map<String, dynamic> toJson() => {
        'setupComplete': setupComplete,
        'spanishVariant': spanishVariant.name,
        'caregiver1': caregiver1,
        'caregiver2': caregiver2,
        'voiceMode': voiceMode.name,
        'orderMode': orderMode.name,
        'languageOrder': languageOrder,
        'activeWordIds': activeWordIds,
        'customWords': customWords.map((w) => w.toJson()).toList(),
        'photoOverrides': photoOverrides,
        'speechVolume': speechVolume,
        'praiseVolume': praiseVolume,
        'effectsVolume': effectsVolume,
        'micPaused': micPaused,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        setupComplete: json['setupComplete'] as bool? ?? false,
        spanishVariant: SpanishVariant.values.firstWhere(
            (v) => v.name == json['spanishVariant'],
            orElse: () => SpanishVariant.spain),
        caregiver1: json['caregiver1'] as String? ?? 'Mama',
        caregiver2: json['caregiver2'] as String? ?? 'Dada',
        voiceMode: VoiceMode.values.firstWhere(
            (v) => v.name == json['voiceMode'],
            orElse: () => VoiceMode.both),
        orderMode: LanguageOrderMode.values.firstWhere(
            (v) => v.name == json['orderMode'],
            orElse: () => LanguageOrderMode.fixed),
        languageOrder:
            (json['languageOrder'] as List?)?.cast<String>() ?? ['en', 'ro', 'es'],
        activeWordIds: (json['activeWordIds'] as List?)?.cast<String>() ?? [],
        customWords: (json['customWords'] as List?)
                ?.map((e) => WordEntry.fromJson(Map<String, dynamic>.from(e)))
                .toList() ??
            [],
        photoOverrides:
            Map<String, String>.from(json['photoOverrides'] as Map? ?? {}),
        speechVolume: (json['speechVolume'] as num?)?.toDouble() ?? 1.0,
        praiseVolume: (json['praiseVolume'] as num?)?.toDouble() ?? 0.9,
        effectsVolume: (json['effectsVolume'] as num?)?.toDouble() ?? 0.7,
        micPaused: json['micPaused'] as bool? ?? false,
      );
}
