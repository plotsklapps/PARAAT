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

String formatMediaDuration(Duration duration) {
  final minutes = twoDigits(duration.inMinutes.remainder(60));
  final seconds = twoDigits(duration.inSeconds.remainder(60));
  return '$minutes:$seconds';
}
