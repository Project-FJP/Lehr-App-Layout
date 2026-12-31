/// Sensory channels allowed in `sensory_cues[].channel`.
abstract final class SensoryChannel {
  static const String movement = 'movement';
  static const String visual = 'visual';
  static const String sound = 'sound';
  static const String smell = 'smell';
  static const String taste = 'taste';
  static const String touch = 'touch';

  static const List<String> all = <String>[
    movement,
    visual,
    sound,
    smell,
    taste,
    touch,
  ];
}

/// Values allowed in `user_knowledge_profile.sensory_mode`.
abstract final class SensoryMode {
  static const String active = 'active';
  static const String commute = 'commute';
}

/// One curated entry of `micro_chunks.sensory_cues_json`.
class SensoryCue {
  const SensoryCue({
    required this.channel,
    required this.activePromptMd,
    required this.commutePromptMd,
  });

  factory SensoryCue.fromMap(Map<String, Object?> map) {
    return SensoryCue(
      channel: map['channel']! as String,
      activePromptMd: map['active_prompt_md']! as String,
      commutePromptMd: map['commute_prompt_md']! as String,
    );
  }

  final String channel;
  final String activePromptMd;
  final String commutePromptMd;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'channel': channel,
      'active_prompt_md': activePromptMd,
      'commute_prompt_md': commutePromptMd,
    };
  }
}

/// Prompt ready for display in the chosen sensory mode.
class ResolvedSensoryCue {
  const ResolvedSensoryCue({required this.channel, required this.promptMd});

  final String channel;
  final String promptMd;
}

/// Picks or phrases sensory prompts according to SPEC_V4.md Teil 2.6.
class SensoryCueResolver {
  const SensoryCueResolver();

  /// Resolves curated [cues] in the order of [SensoryChannel.all].
  List<ResolvedSensoryCue> resolve({
    required List<SensoryCue> cues,
    required String sensoryMode,
  }) {
    _checkMode(sensoryMode);
    for (final SensoryCue cue in cues) {
      _checkChannel(cue.channel);
    }
    return <ResolvedSensoryCue>[
      for (final String channel in SensoryChannel.all)
        for (final SensoryCue cue in cues)
          if (cue.channel == channel)
            ResolvedSensoryCue(
              channel: channel,
              promptMd: sensoryMode == SensoryMode.active
                  ? cue.activePromptMd
                  : cue.commutePromptMd,
            ),
    ];
  }

  /// Generic prompt for [term] when a chunk has no curated cue for [channel].
  String fallbackPrompt({
    required String channel,
    required String sensoryMode,
    required String term,
  }) {
    _checkMode(sensoryMode);
    _checkChannel(channel);
    final bool active = sensoryMode == SensoryMode.active;
    return switch (channel) {
      SensoryChannel.movement => active
          ? 'Steh auf und stelle „$term“ mit einer Geste dar.'
          : 'Stell dir vor, wie du „$term“ mit einer Geste darstellst. Bleib dabei ruhig.',
      SensoryChannel.visual => active
          ? 'Zeichne „$term“ mit dem Finger in die Luft.'
          : 'Stell dir „$term“ als klares Bild mit Farbe und Größe vor.',
      SensoryChannel.sound => active
          ? 'Sprich „$term“ zweimal laut und deutlich aus.'
          : 'Höre „$term“ zweimal in Gedanken, ohne die Lippen zu bewegen.',
      SensoryChannel.smell => active
          ? 'Atme durch die Nase ein und benenne laut einen Geruch, der zu „$term“ passt.'
          : 'Stell dir einen Geruch vor, der zu „$term“ passt.',
      SensoryChannel.taste => active
          ? 'Benenne laut einen Geschmack, der zu „$term“ passt, und bewege dazu die Zunge.'
          : 'Stell dir einen Geschmack vor, der zu „$term“ passt.',
      _ => active
          ? 'Berühre einen Gegenstand in deiner Nähe und verbinde das Gefühl laut mit „$term“.'
          : 'Stell dir vor, wie sich „$term“ in deiner Hand anfühlt.',
    };
  }

  static void _checkMode(String mode) {
    if (mode != SensoryMode.active && mode != SensoryMode.commute) {
      throw ArgumentError.value(mode, 'sensoryMode', 'Unknown sensory mode.');
    }
  }

  static void _checkChannel(String channel) {
    if (!SensoryChannel.all.contains(channel)) {
      throw ArgumentError.value(channel, 'channel', 'Unknown sensory channel.');
    }
  }
}
