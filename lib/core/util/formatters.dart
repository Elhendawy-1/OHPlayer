class Formatters {
  const Formatters._();

  static String formatDuration(Duration duration) {
    final safeMs = duration.inMilliseconds < 0 ? 0 : duration.inMilliseconds;
    final totalSeconds = safeMs ~/ 1000;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$mm:$ss';
    }
    return '$mm:$ss';
  }

  static String formatDurationMs(int ms) {
    return formatDuration(Duration(milliseconds: ms < 0 ? 0 : ms));
  }

  static String formatFileSize(int bytes) {
    final safeBytes = bytes < 0 ? 0 : bytes;
    const kb = 1024.0;
    const mb = kb * 1024.0;
    const gb = mb * 1024.0;
    if (safeBytes >= gb) {
      return '${(safeBytes / gb).toStringAsFixed(2)} GB';
    }
    if (safeBytes >= mb) {
      return '${(safeBytes / mb).toStringAsFixed(1)} MB';
    }
    if (safeBytes >= kb) {
      return '${(safeBytes / kb).toStringAsFixed(0)} KB';
    }
    return '$safeBytes B';
  }

  static String cleanDisplayTitle(String displayName) {
    final trimmed = displayName.trim();
    final lastDot = trimmed.lastIndexOf('.');
    if (lastDot > 0 && trimmed.length - lastDot <= 6) {
      return trimmed
          .substring(0, lastDot)
          .replaceAll('.', ' ')
          .replaceAll('_', ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }
    return trimmed.replaceAll('_', ' ').trim();
  }

  static String ltrIsolate(String text) => '\u2066$text\u2069';

  static String formatSkipLabel(int seconds, {required bool isForward}) {
    final safe = seconds.clamp(1, 300);
    return isForward ? '+${safe}s' : '-${safe}s';
  }

  static String formatClockTime(
    DateTime time, {
    bool use24Hour = false,
    String amLabel = 'AM',
    String pmLabel = 'PM',
  }) {
    final minute = time.minute.toString().padLeft(2, '0');
    if (use24Hour) {
      final hour24 = time.hour.toString().padLeft(2, '0');
      return '$hour24:$minute';
    }
    final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final suffix = time.hour >= 12 ? pmLabel : amLabel;
    return '$hour12:$minute $suffix';
  }

  static String formatEndsAt(
    DateTime now,
    Duration remaining, {
    bool use24Hour = false,
    String amLabel = 'AM',
    String pmLabel = 'PM',
  }) {
    final target = now.add(remaining.isNegative ? Duration.zero : remaining);
    return formatClockTime(
      target,
      use24Hour: use24Hour,
      amLabel: amLabel,
      pmLabel: pmLabel,
    );
  }
}
