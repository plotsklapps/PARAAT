/// Gedeelde opmaak- en pad-hulpfuncties voor IkRedMe
String twoDigits(int value) => value.toString().padLeft(2, '0');

String normalizeRelativePath(String relativePath) =>
    relativePath.replaceFirst(RegExp(r'^/+'), '');

String formatByteSize(int bytes, {String emptyLabel = 'Onbekende grootte'}) {
  if (bytes <= 0) return emptyLabel;
  final mb = bytes / (1024 * 1024);
  if (mb >= 1024) {
    return '${(mb / 1024).toStringAsFixed(2)} GB';
  }
  return '${mb.toStringAsFixed(1)} MB';
}

String formatMegabytes(int bytes) =>
    '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

String formatDistanceMeters(double meters) {
  if (meters >= 1000) {
    final km = (meters / 1000).toStringAsFixed(1).replaceAll('.', ',');
    return '$km km';
  }
  return '${meters.round()} m';
}

String formatDurationSeconds(double seconds) {
  final totalMin = (seconds / 60).round().clamp(1, 99999);
  if (totalMin < 60) {
    return '$totalMin min';
  }
  final hours = totalMin ~/ 60;
  final rem = totalMin % 60;
  if (rem == 0) return '$hours u';
  return '$hours u $rem min';
}

String formatDutchDate(
  DateTime? dt, {
  String fallback = 'Nog niet gecontroleerd',
}) {
  if (dt == null) return fallback;
  return '${twoDigits(dt.day)}-${twoDigits(dt.month)}-${dt.year}';
}

String formatHourMinute(
  DateTime? dt, {
  String fallback = 'Nog niet gesynchroniseerd',
}) {
  if (dt == null) return fallback;
  return '${twoDigits(dt.hour)}:${twoDigits(dt.minute)}';
}

String formatDutchDateTimeShort(DateTime? dt) {
  if (dt == null) return '';
  final local = dt.toLocal();
  return '${twoDigits(local.day)}-${twoDigits(local.month)} '
      '${twoDigits(local.hour)}:${twoDigits(local.minute)}';
}

String formatDutchDateTimeFull(DateTime dt) {
  final local = dt.toLocal();
  return '${formatDutchDate(local)} om ${formatHourMinute(local)}';
}

String formatDutchValidity(DateTime? utcExpires) {
  if (utcExpires == null) return '';
  return 'Geldig t/m ${formatDutchDateTimeShort(utcExpires)}';
}

/// Parseert een release-datum of versie-string (bijv. `2026.12.01` of ISO-8601).
DateTime? parseReleaseDate(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  final normalized = raw.trim().replaceAll('.', '-');
  return DateTime.tryParse(normalized);
}

/// Formatteert een RSS-publicatiedatum (ISO-8601 of RFC-822) naar `dd-MM HH:mm`.
String formatRssPubDate(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final iso = DateTime.tryParse(trimmed);
  if (iso != null) return formatDutchDateTimeShort(iso);

  // RFC-822 formaat zoals "Mon, 28 Dec 2026 14:35:00 +0100"
  final match = RegExp(
    r'(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})\s+(\d{2}):(\d{2})',
  ).firstMatch(trimmed);
  if (match == null) return trimmed;

  const months = <String, String>{
    'jan': '01',
    'feb': '02',
    'mar': '03',
    'apr': '04',
    'may': '05',
    'jun': '06',
    'jul': '07',
    'aug': '08',
    'sep': '09',
    'oct': '10',
    'nov': '11',
    'dec': '12',
  };
  final day = match.group(1)!.padLeft(2, '0');
  final month = months[match.group(2)!.toLowerCase()];
  if (month == null) return trimmed;
  final hour = match.group(4)!;
  final minute = match.group(5)!;
  return '$day-$month $hour:$minute';
}

String formatMediaDuration(Duration duration) {
  final minutes = twoDigits(duration.inMinutes.remainder(60));
  final seconds = twoDigits(duration.inSeconds.remainder(60));
  return '$minutes:$seconds';
}
