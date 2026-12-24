import 'dart:async';

import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/net/live_connection.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/json/play_json.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/state/app_core.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/foundation.dart';

/// A pitch I own or work at.
class ManagedPitch {
  const ManagedPitch({required this.id, required this.mine, required this.staff});

  final String id;

  /// I own it. Staff see the bookings; only the owner changes price and people.
  final bool mine;
  final List<String> staff;
}

/// One day of a pitch from its own side.
class PitchDay extends Load {
  List<Booking> bookings = const <Booking>[];
}

/// The last 30 days of a pitch, and what is coming.
class PitchFigures extends Load {
  int bookings = 0;
  int noShows = 0;
  int online = 0;
  int cash = 0;
  int ahead = 0;
  int aheadMoney = 0;
}

/// What an owner types about a pitch.
class PitchForm {
  const PitchForm({
    required this.nameAr,
    required this.nameEn,
    required this.cityId,
    required this.districtId,
    required this.type,
    required this.surface,
    required this.price,
    required this.facilities,
    required this.openHour,
    required this.closeHour,
    required this.phone,
    required this.about,
    required this.latitude,
    required this.longitude,
    required this.keepPhotos,
    required this.newPhotos,
  });

  final String nameAr;
  final String nameEn;
  final String cityId;
  final String? districtId;
  final VenueType type;
  final PitchSurface surface;
  final int price;
  final List<Facility> facilities;
  final int openHour;
  final int closeHour;
  final String phone;
  final String about;
  final double? latitude;
  final double? longitude;

  /// Ids of photos that stay, and files to add after them.
  final List<String> keepPhotos;
  final List<OutgoingFile> newPhotos;
}

/// The pitch owner's side: bookings by day, cash received, no-shows, closed
/// hours, phone bookings, staff, price and photos.
class PitchManager extends ChangeNotifier {
  PitchManager(this._core) {
    _hearing = _core.live.events.listen((LiveEvent event) {
      if (event.topic == 'bookings' || event.type == 'back') {
        _again.poke();
      }
    });
  }

  final AppCore _core;
  late final StreamSubscription<LiveEvent> _hearing;
  late final Refresher _again = Refresher(_refreshDays);

  final Load load = Load();
  List<ManagedPitch> pitches = const <ManagedPitch>[];
  final Map<String, PitchDay> _days = <String, PitchDay>{};
  final Map<String, PitchFigures> _figures = <String, PitchFigures>{};

  @override
  void dispose() {
    unawaited(_hearing.cancel());
    _again.dispose();
    super.dispose();
  }

  void reset() {
    pitches = const <ManagedPitch>[];
    _days.clear();
    _figures.clear();
    load.reset();
    notifyListeners();
  }

  Future<void> loadPitches() =>
      load.run(() async => _keep(await _core.get('/manage/venues/')), notifyListeners);

  void _keep(Json answer) {
    final List<ManagedPitch> found = <ManagedPitch>[];
    for (final Json j in answer.objects('venues')) {
      _core.directory.putVenue(venueFromJson(j));
      found.add(ManagedPitch(id: j.text('id'), mine: j.flag('mine'), staff: j.texts('staff')));
    }
    pitches = found;
  }

  ManagedPitch? pitch(String id) => pitches.where((ManagedPitch p) => p.id == id).firstOrNull;

  // ------------------------------------------------------------------ days --

  PitchDay day(String pitchId, DateTime day) =>
      _days.putIfAbsent('$pitchId/${toServerDay(day)}', PitchDay.new);

  Future<void> loadDay(String pitchId, DateTime when) => _loadDay('$pitchId/${toServerDay(when)}');

  Future<void> _loadDay(String key) async {
    final PitchDay d = _days.putIfAbsent(key, PitchDay.new);
    final [String pitchId, String on] = key.split('/');
    await d.run(() async {
      final Json answer = await _core.get('/manage/venues/$pitchId/days/$on/');
      d.bookings = answer.objects('bookings').map(bookingFromJson).toList();
    }, notifyListeners);
  }

  /// Someone booked or cancelled: read the days that are on the screen again.
  Future<void> _refreshDays() async {
    await Future.wait(<Future<void>>[
      for (final MapEntry<String, PitchDay> e in _days.entries)
        if (e.value.ready) _loadDay(e.key),
    ]);
  }

  PitchFigures figures(String pitchId) => _figures.putIfAbsent(pitchId, PitchFigures.new);

  Future<void> loadFigures(String pitchId) {
    final PitchFigures f = figures(pitchId);
    return f.run(() async {
      final Json answer = await _core.get('/manage/venues/$pitchId/summary/');
      final Json ahead = answer.object('ahead') ?? const <String, dynamic>{};
      f
        ..bookings = answer.whole('bookings')
        ..noShows = answer.whole('no_shows')
        ..online = answer.whole('online')
        ..cash = answer.whole('cash')
        ..ahead = ahead.whole('n')
        ..aheadMoney = ahead.whole('money');
    }, notifyListeners);
  }

  /// `paid`, `no_show`, `cancel` or `open`.
  Future<Outcome<void>> act(Booking b, String action) => attempt(() async {
    await _core.post('/manage/bookings/${b.id}/$action/');
    await _refreshDays();
  });

  /// Writes in an hour from the pitch's side: a phone booking, or a closure
  /// when no name is given.
  Future<Outcome<void>> closeTime(
    String pitchId, {
    required DateTime start,
    required int minutes,
    String note = '',
    String guestName = '',
    String guestPhone = '',
    int total = 0,
  }) => attempt(() async {
    await _core.post('/manage/venues/$pitchId/close/', <String, Object>{
      'start': toServerTime(start),
      'minutes': minutes,
      'note': note.trim(),
      'guest_name': guestName.trim(),
      'guest_phone': guestPhone.trim(),
      'total': total,
    });
    await _refreshDays();
  });

  // ----------------------------------------------------------------- staff --

  Future<Outcome<void>> addStaff(String pitchId, String username) => attempt(() async {
    await _core.post('/manage/venues/$pitchId/staff/', <String, String>{'username': username.trim()});
    await loadPitches();
  });

  Future<Outcome<void>> removeStaff(String pitchId, String userId) => attempt(() async {
    await _core.delete('/manage/venues/$pitchId/staff/$userId/');
    await loadPitches();
  });

  // ------------------------------------------------------------- the pitch --

  /// A new pitch (it waits for approval), or changes to [pitchId].
  Future<Outcome<void>> save(PitchForm f, {String? pitchId}) => attempt(() async {
    final List<String> photos = <String>[...f.keepPhotos];
    for (final OutgoingFile file in f.newPhotos) {
      photos.add(await _core.upload(file));
    }
    final Map<String, Object?> body = <String, Object?>{
      'name_ar': f.nameAr.trim(),
      'name_en': f.nameEn.trim(),
      'city_id': f.cityId,
      'district_id': f.districtId,
      'kind': f.type.name,
      'surface': f.surface.name,
      'price_per_hour': f.price,
      'facilities': <String>[for (final Facility x in f.facilities) x.name],
      'open_hour': f.openHour,
      'close_hour': f.closeHour,
      'phone': f.phone.trim(),
      'about_ar': f.about.trim(),
      'latitude': f.latitude,
      'longitude': f.longitude,
      'photo_ids': photos,
    };
    if (pitchId == null) {
      await _core.post('/manage/venues/', body);
    } else {
      await _core.patch('/manage/venues/$pitchId/', body);
    }
    await loadPitches();
  });

  /// A paused pitch takes no new bookings; the ones it has stay.
  Future<Outcome<void>> setPaused(String pitchId, {required bool paused}) => attempt(() async {
    await _core.patch('/manage/venues/$pitchId/', <String, bool>{'paused': paused});
    await loadPitches();
  });
}
