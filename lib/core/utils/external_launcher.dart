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
