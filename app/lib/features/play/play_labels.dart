import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';

/// Words and icons for the Play tab's data, in one place so a match card, a
/// match screen and a notification all call it the same thing.

Bi matchKindLabel(MatchKind k) => switch (k) {
  MatchKind.open => const Bi('مفتوحة', 'Open'),
  MatchKind.friendly => const Bi('ودية', 'Friendly'),
  MatchKind.challenge => const Bi('تحدٍّ', 'Challenge'),
};

IconData matchKindIcon(MatchKind k) => switch (k) {
  MatchKind.open => Icons.public_rounded,
  MatchKind.friendly => Icons.handshake_outlined,
  MatchKind.challenge => Icons.sports_mma_rounded,
};

Bi matchStatusLabel(MatchStatus s) => switch (s) {
  MatchStatus.open => const Bi('مفتوحة للانضمام', 'Open to join'),
  MatchStatus.confirmed => const Bi('مؤكدة', 'Confirmed'),
  MatchStatus.finished => const Bi('انتهت', 'Finished'),
  MatchStatus.cancelled => const Bi('أُلغيت', 'Cancelled'),
};

Bi bookingStatusLabel(BookingStatus s) => switch (s) {
  BookingStatus.pending => const Bi('قيد التأكيد', 'Pending'),
  BookingStatus.confirmed => const Bi('مؤكد', 'Confirmed'),
  BookingStatus.cancelled => const Bi('ملغي', 'Cancelled'),
  BookingStatus.completed => const Bi('منتهٍ', 'Completed'),
  BookingStatus.noShow => const Bi('لم يحضر', 'No show'),
  BookingStatus.blocked => const Bi('مغلق', 'Closed'),
};

UiBadgeVariant bookingStatusVariant(BookingStatus s) => switch (s) {
  BookingStatus.pending => UiBadgeVariant.warning,
  BookingStatus.confirmed => UiBadgeVariant.success,
  BookingStatus.cancelled => UiBadgeVariant.destructive,
  BookingStatus.completed => UiBadgeVariant.secondary,
  BookingStatus.noShow => UiBadgeVariant.destructive,
  BookingStatus.blocked => UiBadgeVariant.outline,
};

Bi tournamentStatusLabel(TournamentStatus s) => switch (s) {
  TournamentStatus.registration => const Bi('التسجيل مفتوح', 'Registration open'),
  TournamentStatus.ongoing => const Bi('جارية', 'Ongoing'),
  TournamentStatus.finished => const Bi('انتهت', 'Finished'),
  TournamentStatus.cancelled => const Bi('أُلغيت', 'Called off'),
};

UiBadgeVariant tournamentStatusVariant(TournamentStatus s) => switch (s) {
  TournamentStatus.registration => UiBadgeVariant.brand,
  TournamentStatus.ongoing => UiBadgeVariant.success,
  TournamentStatus.finished => UiBadgeVariant.secondary,
  TournamentStatus.cancelled => UiBadgeVariant.destructive,
};

Bi teamRoleLabel(TeamRole r) => switch (r) {
  TeamRole.captain => const Bi('القائد', 'Captain'),
  TeamRole.vice => const Bi('نائب القائد', 'Vice captain'),
  TeamRole.player => const Bi('لاعب', 'Player'),
};

IconData facilityIcon(Facility f) => switch (f) {
  Facility.lighting => Icons.lightbulb_outline_rounded,
  Facility.parking => Icons.local_parking_rounded,
  Facility.lockers => Icons.checkroom_rounded,
  Facility.cafe => Icons.local_cafe_rounded,
  Facility.water => Icons.water_drop_outlined,
  Facility.firstAid => Icons.medical_services_outlined,
  Facility.seating => Icons.event_seat_rounded,
  Facility.wifi => Icons.wifi_rounded,
};

/// Pages on the server that anyone can open, also without the app.
String matchLink(BuildContext context, String matchId) => '${context.app.address.base}/m/$matchId';

String venueLink(BuildContext context, String venueId) => '${context.app.address.base}/v/$venueId';

String tournamentLink(BuildContext context, String tournamentId) =>
    '${context.app.address.base}/t/$tournamentId';
