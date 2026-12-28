import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/paraat_common_widgets.dart';

/// Opent een externe HTTP(S)-URL en toont zo nodig een foutmelding via SnackBar.
Future<void> launchExternalUrl(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!launched && context.mounted) {
    showParaatSnackBar(context, 'Kon link niet openen: $url');
  }
}

/// Opent de telefoon-app voor een telefoonnummer.
Future<void> launchPhoneCall(BuildContext context, String phoneNumber) async {
  final cleaned = phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
  if (cleaned.isEmpty) return;
  final uri = Uri(scheme: 'tel', path: cleaned);
  final launched = await launchUrl(uri);
  if (!launched && context.mounted) {
    showParaatSnackBar(context, 'Kon telefoonnummer niet bellen: $phoneNumber');
  }
}

/// Opent een bestemming in de eigen navigatie-app van de gebruiker
/// (Android: `geo:` kiezer voor Google Maps/Waze/OsmAnd/etc. met web-fallback;
/// iOS/macOS: Apple Kaarten; overig/web: Google Maps).
Future<void> launchExternalNavigation(
  BuildContext context, {
  required double lat,
  required double lng,
  String? label,
}) async {
  final coords = '${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}';
  final cleanLabel = (label ?? '').trim();

  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    final geoQuery = cleanLabel.isNotEmpty ? '$coords($cleanLabel)' : coords;
    final geoUri = Uri(
      scheme: 'geo',
      path: '0,0',
      queryParameters: {'q': geoQuery},
    );
    if (await launchUrl(geoUri, mode: LaunchMode.externalApplication)) {
      return;
    }
  }

  final fallbackUri =
      (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.macOS))
      ? Uri.https('maps.apple.com', '/', {
          'daddr': coords,
          if (cleanLabel.isNotEmpty) 'q': cleanLabel,
        })
      : Uri.https('www.google.com', '/maps/dir/', {
          'api': '1',
          'destination': coords,
        });

  final launched = await launchUrl(
    fallbackUri,
    mode: LaunchMode.externalApplication,
  );
  if (!launched && context.mounted) {
    showParaatSnackBar(
      context,
      'Geen externe navigatie-app beschikbaar op dit toestel.',
    );
  }
}
