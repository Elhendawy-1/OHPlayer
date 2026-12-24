enum PlayerActionButton {
  lock('lock'),
  subtitles('subtitles'),
  audioFx('audio_fx'),
  speed('speed'),
  resize('resize'),
  mute('mute'),
  rotate('rotate'),
  pip('pip'),
  backgroundAudio('background_audio'),
  decoder('decoder'),
  nightFilter('night_filter'),
  stats('stats'),
  tools('tools');

  const PlayerActionButton(this.key);
  final String key;

  static const List<PlayerActionButton> defaultOrder = [
    PlayerActionButton.speed,
    PlayerActionButton.subtitles,
    PlayerActionButton.resize,
    PlayerActionButton.rotate,
  ];

  static PlayerActionButton? fromKey(String key) {
    final clean = key.trim();
    for (final button in PlayerActionButton.values) {
      if (button.key == clean) return button;
    }
    return null;
  }

  static String serialize(List<PlayerActionButton> buttons) {
    final seen = <PlayerActionButton>{};
    final unique = <String>[];
    for (final b in buttons) {
      if (seen.add(b)) unique.add(b.key);
    }
    return unique.join(',');
  }

  static List<PlayerActionButton> deserialize(String? raw) {
    if (raw == null || raw.trim().isEmpty) return List.of(defaultOrder);
    final seen = <PlayerActionButton>{};
    final parsed = <PlayerActionButton>[];
    for (final token in raw.split(',')) {
      final btn = fromKey(token);
      if (btn != null && seen.add(btn)) {
        parsed.add(btn);
      }
    }
    return parsed.isEmpty ? List.of(defaultOrder) : parsed;
  }
}
