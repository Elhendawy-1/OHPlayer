class BookmarkLabelFormatter {
  const BookmarkLabelFormatter._();

  static final RegExp _legacyTimestampPattern = RegExp(
    r'^Bookmark\s*@\s*\d{1,2}:\d{2}(?::\d{2})?$',
    caseSensitive: false,
  );

  static String editableInitialName(String existingLabel) {
    final trimmed = existingLabel.trim();
    if (trimmed.toLowerCase() == 'marker' ||
        _legacyTimestampPattern.hasMatch(trimmed)) {
      return '';
    }
    return trimmed;
  }

  static String resolveSavedLabel(String? input, String defaultLabel) {
    final trimmed = input?.trim();
    return (trimmed != null && trimmed.isNotEmpty) ? trimmed : defaultLabel;
  }
}
