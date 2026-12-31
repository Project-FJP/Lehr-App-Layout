/// One short, unscored warm-up impulse shown before a session.
class BrainWarmup {
  const BrainWarmup({
    required this.warmupId,
    required this.title,
    required this.instructionMd,
  });

  final String warmupId;
  final String title;
  final String instructionMd;

  /// Planned duration of every warm-up (SPEC_V4.md Teil 2.3).
  static const int estimatedSeconds = 30;
}

/// Daily warm-up catalog. Skipping has no penalty and creates no review event.
abstract final class BrainWarmupCatalog {
  static const List<BrainWarmup> all = <BrainWarmup>[
    BrainWarmup(
      warmupId: 'breath_focus',
      title: 'Ruhig ankommen',
      instructionMd:
          'Atme dreimal langsam ein und aus. Richte den Blick auf einen festen Punkt.',
    ),
    BrainWarmup(
      warmupId: 'category_recall',
      title: 'Kategorie aktivieren',
      instructionMd:
          'Nenne im Kopf fünf Dinge, die auf einen gedeckten Tisch gehören.',
    ),
    BrainWarmup(
      warmupId: 'visual_scene',
      title: 'Bild einstimmen',
      instructionMd:
          'Stell dir einen vertrauten Raum vor. Geh ihn im Kopf von links nach rechts durch.',
    ),
    BrainWarmup(
      warmupId: 'yesterday_recall',
      title: 'Kurz zurückblicken',
      instructionMd:
          'Erinnere dich an eine Sache, die du zuletzt gelernt hast. Fasse sie in einem Satz zusammen.',
    ),
  ];

  /// Returns the warm-up for a calendar day, for example days since epoch.
  ///
  /// The caller derives [dayIndex] from the local calendar, so this stays
  /// clock-free.
  static BrainWarmup forDay(int dayIndex) => all[dayIndex % all.length];
}
