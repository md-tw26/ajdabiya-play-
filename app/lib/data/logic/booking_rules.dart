// Booking rules as plain Dart, so they can be tested without Flutter. They only
// explain things on the screen (which hours to draw, what a cancellation gives
// back); the server applies its own copy (bookings/hours.py, service.py) and
// has the last word.

import 'package:ajdabiya_play/data/models/play_models.dart';

/// The lengths a pitch can be booked for, in minutes.
const List<int> kBookingMinutes = <int>[60, 90, 120];

/// Cancel at least this long before kickoff for a full refund.
const Duration kFullRefundWindow = Duration(hours: 6);

enum RefundTier { full, half, none }

RefundTier refundTier(DateTime start, DateTime now) {
  final Duration until = start.difference(now);
  if (until >= kFullRefundWindow) {
    return RefundTier.full;
  }
  if (until > Duration.zero) {
    return RefundTier.half;
  }
  return RefundTier.none;
}

/// What a cancellation gives back of the [paid] amount.
int refundAmount(int paid, DateTime start, DateTime now) => switch (refundTier(start, now)) {
  RefundTier.full => paid,
  RefundTier.half => paid ~/ 2,
  RefundTier.none => 0,
};

/// Whether two time ranges share any minute. Back-to-back ranges do not.
bool timesOverlap(DateTime aStart, int aMinutes, DateTime bStart, int bMinutes) {
  final DateTime aEnd = aStart.add(Duration(minutes: aMinutes));
  final DateTime bEnd = bStart.add(Duration(minutes: bMinutes));
  return aStart.isBefore(bEnd) && bStart.isBefore(aEnd);
}

/// The hourly start times on [day] at which a booking of [minutes] fits inside
/// the venue's opening hours. A closing hour past 24 runs into the next night.
List<DateTime> startTimes(Venue venue, DateTime day, int minutes) {
  final DateTime closes = DateTime(day.year, day.month, day.day, venue.closeHour);
  final List<DateTime> out = <DateTime>[];
  for (int h = venue.openHour; h < venue.closeHour; h++) {
    final DateTime start = DateTime(day.year, day.month, day.day, h);
    if (!start.add(Duration(minutes: minutes)).isAfter(closes)) {
      out.add(start);
    }
  }
  return out;
}

int priceFor(int pricePerHour, int minutes) => (pricePerHour * minutes / 60).round();
