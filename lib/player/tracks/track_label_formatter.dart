class MediaTrackOption {
  const MediaTrackOption({
    required this.id,
    required this.label,
    this.language,
    this.isSelected = false,
  });

  final String id;
  final String label;
  final String? language;
  final bool isSelected;
}

class TrackLabelFormatter {
  const TrackLabelFormatter._();

  static const Map<String, String> _langNames = {
    'en': 'English',
    'eng': 'English',
    'ar': 'Arabic',
    'ara': 'Arabic',
    'fr': 'French',
    'fre': 'French',
    'fra': 'French',
    'es': 'Spanish',
    'spa': 'Spanish',
    'de': 'German',
    'ger': 'German',
    'deu': 'German',
    'ja': 'Japanese',
    'jpn': 'Japanese',
    'ko': 'Korean',
    'kor': 'Korean',
    'zh': 'Chinese',
    'zho': 'Chinese',
    'chi': 'Chinese',
    'tr': 'Turkish',
    'tur': 'Turkish',
    'hi': 'Hindi',
    'hin': 'Hindi',
    'ru': 'Russian',
    'rus': 'Russian',
    'it': 'Italian',
    'ita': 'Italian',
    'pt': 'Portuguese',
    'por': 'Portuguese',
  };

  static String formatAudioTrackLabel({
    String? label,
    String? language,
    String? codec,
    int? channelCount,
    required int fallbackIndex,
  }) {
    final parts = <String>[];
    final cleanLabel = label?.trim();
    final langTag = _cleanLangTag(language);

    if (cleanLabel != null && cleanLabel.isNotEmpty) {
      parts.add(cleanLabel);
    } else if (langTag != null) {
      parts.add(_langDisplayName(langTag));
    } else {
      parts.add('Audio $fallbackIndex');
    }

    final cleanCodec = codec?.split('/').last.trim().toUpperCase();
    if (cleanCodec != null && cleanCodec.isNotEmpty) {
      parts.add(cleanCodec);
    }

    switch (channelCount) {
      case 1:
        parts.add('Mono');
      case 2:
        parts.add('Stereo');
      case 6:
        parts.add('5.1');
      case 8:
        parts.add('7.1');
    }
    return parts.join(' · ');
  }

  static String formatSubtitleTrackLabel({
    String? label,
    String? language,
    String? codec,
    required int fallbackIndex,
  }) {
    final cleanLabel = label?.trim();
    final langTag = _cleanLangTag(language);
    final upperLang = langTag?.toUpperCase();

    if (cleanLabel != null && cleanLabel.isNotEmpty && upperLang != null) {
      return '$cleanLabel ($upperLang)';
    }
    if (cleanLabel != null && cleanLabel.isNotEmpty) {
      return cleanLabel;
    }
    if (langTag != null) {
      return '${_langDisplayName(langTag)} ($upperLang)';
    }
    return 'Track $fallbackIndex';
  }

  static String? _cleanLangTag(String? raw) {
    final tag = raw?.trim();
    if (tag == null || tag.isEmpty || tag.toLowerCase() == 'und') {
      return null;
    }
    return tag;
  }

  static String _langDisplayName(String tag) {
    final lower = tag.toLowerCase().split(RegExp(r'[-_]')).first;
    return _langNames[lower] ?? tag.toUpperCase();
  }
}
