import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens an address outside the app: a payment page, a map, a phone call.
/// Says so when the phone has nothing that can open it.
Future<bool> openLink(BuildContext context, Uri address) async {
  final String failed = context.t('تعذّر فتح الرابط', 'The link could not be opened');
  bool opened = false;
  try {
    opened = await launchUrl(address, mode: LaunchMode.externalApplication);
  } on Object catch (problem) {
    debugPrint('open link: $problem');
  }
  if (!opened) {
    UiToast.error(failed);
  }
  return opened;
}

/// Shows a pitch on the phone's map: its exact place when the owner marked it,
/// a search for its name and city otherwise.
Future<void> openPitchOnMap(BuildContext context, Venue v) async {
  final String place = v.onMap ? '${v.latitude},${v.longitude}' : '${v.name.ar} ${v.city.ar} ليبيا';
  await openLink(
    context,
    Uri.https('www.google.com', '/maps/search/', <String, String>{'api': '1', 'query': place}),
  );
}

Future<void> callPhone(BuildContext context, String number) async {
  await openLink(context, Uri(scheme: 'tel', path: number.replaceAll(RegExp(r'[^+0-9]'), '')));
}
