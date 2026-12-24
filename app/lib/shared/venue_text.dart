import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';

/// "3.2 km from the centre", or nothing for a pitch that is not on the map.
/// The app does not ask where the phone is, so it never says "from you".
String distanceText(BuildContext context, Venue v) {
  if (!v.onMap) {
    return '';
  }
  final String n = v.distanceKm < 10 ? v.distanceKm.toStringAsFixed(1) : v.distanceKm.round().toString();
  return context.t('$n كم عن المركز', '$n km from centre');
}

/// "Al-Sharqi, Ajdabiya".
String cityPlace(BuildContext context, Venue v) => <String>[
  context.bi(v.district),
  context.bi(v.city),
].where((String part) => part.isNotEmpty).join(context.t('، ', ', '));

/// "Al-Sharqi · 3.2 km from centre", in one line.
String venuePlace(BuildContext context, Venue v, {bool withCity = false}) => <String>[
  withCity ? cityPlace(context, v) : context.bi(v.district),
  distanceText(context, v),
].where((String part) => part.isNotEmpty).join(' · ');
