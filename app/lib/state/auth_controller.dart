import 'dart:async';

import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/net/key_store.dart';
import 'package:ajdabiya_play/core/net/live_connection.dart';
import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/json/people_json.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/state/app_core.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/foundation.dart';

/// [unreachable]: this phone is signed in, but the server did not answer when
/// the app started.
enum AuthStatus { booting, unreachable, signedOut, signedIn, guest }

/// A one-time code on its way to a phone.
class CodeSent {
  const CodeSent({required this.id, required this.phone, required this.resendIn, this.testCode});

  factory CodeSent.fromJson(Json j) => CodeSent(
    id: j.text('challenge_id'),
    phone: j.text('phone'),
    resendIn: Duration(seconds: j.whole('resend_in')),
    testCode: j.textOrNull('test_code'),
  );

  final String id;

  /// "091 ••• ••78"; empty when the server does not say.
  final String phone;
  final Duration resendIn;

  /// Only a server in test mode sends it, because no SMS company is connected.
  final String? testCode;
}

/// Who is signed in, and everything about getting in and out.
class AuthController extends ChangeNotifier {
  AuthController(this._core) {
    _core.api.onSignedOut = _ended;
    _live = _core.live.events.listen((LiveEvent event) {
      if (event.type == 'signed_out') {
        _ended();
      } else if (event.topic == 'me' || event.type == 'back') {
        unawaited(refreshMe());
      }
    });
  }

  final AppCore _core;
  late final StreamSubscription<Object?> _live;

  AuthStatus _status = AuthStatus.booting;
  OwnAccount? _account;
  CodeSent? _pending;

  /// The server closed this session (signed out from another phone, or the
  /// password changed). The sign-in screen says so once.
  bool endedElsewhere = false;

  AuthStatus get status => _status;
  bool get isSignedIn => _status == AuthStatus.signedIn;
  bool get isGuest => _status == AuthStatus.guest;

  /// The one-time football profile still has to be filled in.
  bool get needsProfile => isSignedIn && !(_account?.profileDone ?? true);

  /// A sign-up that waits for its code.
  CodeSent? get pending => _pending;

  /// The signed-in account's id, or '' for a guest.
  String get myId => _core.myId;

  UserProfile get me => _core.directory.user(myId);

  OwnAccount? get account => _account;

  AccountSettings get settings => _account?.settings ?? const AccountSettings();

  @override
  void dispose() {
    unawaited(_live.cancel());
    super.dispose();
  }

  // -------------------------------------------------------------- starting --

  /// Restores the saved session, if there is one.
  Future<void> boot() async {
    _status = AuthStatus.booting;
    notifyListeners();
    if (!await _core.api.restore()) {
      _set(AuthStatus.signedOut);
      return;
    }
    try {
      await _enter(await _core.get('/me/'));
    } on ApiFailure catch (problem) {
      if (_status == AuthStatus.booting) {
        _set(problem.unreachable || problem.status >= 500 ? AuthStatus.unreachable : AuthStatus.signedOut);
      }
    }
  }

  void _set(AuthStatus status) {
    _status = status;
    notifyListeners();
  }

  Future<void> _enter(Json answer) async {
    final Json? keys = answer.object('keys');
    if (keys != null) {
      await _core.api.begin(SessionKeys.fromJson(keys));
    }
    _account = accountFromJson(answer.object('me') ?? const <String, dynamic>{});
    _core.myId = _account!.id;
    _pending = null;
    endedElsewhere = false;
    _core.live.start();
    _set(AuthStatus.signedIn);
  }

  /// Reads my profile again: my role, team or numbers changed.
  Future<void> refreshMe() async {
    if (!isSignedIn) {
      return;
    }
    try {
      final Json answer = await _core.get('/me/');
      _account = accountFromJson(answer.object('me') ?? const <String, dynamic>{});
      notifyListeners();
    } on ApiFailure {
      // The next change asks again.
    }
  }

  // --------------------------------------------------------------- sign in --

  static Map<String, String> get _device {
    final String name = kIsWeb
        ? 'Web'
        : switch (defaultTargetPlatform) {
            TargetPlatform.android => 'Android',
            TargetPlatform.iOS => 'iPhone',
            TargetPlatform.windows => 'Windows',
            TargetPlatform.macOS => 'Mac',
            TargetPlatform.linux => 'Linux',
            TargetPlatform.fuchsia => 'Fuchsia',
          };
    return <String, String>{'device': name, 'platform': name.toLowerCase()};
  }

  Future<Outcome<void>> signIn(String identifier, String password) => attempt(() async {
    await _enter(
      await _core.post('/auth/sign-in/', <String, String>{
        'identifier': identifier.trim(),
        'password': password,
        ..._device,
      }),
    );
  });

  void continueAsGuest() {
    _core.live.start();
    _set(AuthStatus.guest);
  }

  Future<void> signOut() async {
    if (isSignedIn) {
      // Without a connection the phone still forgets the keys; the session
      // can be closed later from another device.
      await attempt(() => _core.post('/auth/sign-out/')).timeout(
        const Duration(seconds: 4),
        onTimeout: () => const Outcome<Json>.fail(ApiFailure(ApiFailure.timeout)),
      );
    }
    await _leave();
  }

  Future<void> _leave() async {
    _core.live.stop();
    _core.myId = '';
    _account = null;
    _pending = null;
    await _core.api.forget();
    _set(AuthStatus.signedOut);
  }

  void _ended() {
    if (_status == AuthStatus.signedIn ||
        _status == AuthStatus.unreachable ||
        _status == AuthStatus.booting) {
      endedElsewhere = true;
      unawaited(_leave());
    }
  }

  // --------------------------------------------------------------- sign up --

  Future<Outcome<CodeSent>> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required AccountRole role,
  }) => attempt(() async {
    final Json answer = await _core.post('/auth/sign-up/', <String, String>{
      'name': name.trim(),
      'email': email.trim(),
      'phone': phone,
      'password': password,
      'role': role.name,
    });
    _pending = CodeSent.fromJson(answer);
    notifyListeners();
    return _pending!;
  });

  void cancelSignUp() {
    _pending = null;
    notifyListeners();
  }

  /// Checks the one-time code. On success the account exists and is signed in,
  /// waiting for its football profile.
  Future<Outcome<void>> verifyCode(String code) => attempt(() async {
    await _enter(
      await _core.post('/auth/sign-up/verify/', <String, String>{
        'challenge_id': _pending?.id ?? '',
        'code': code,
        ..._device,
      }),
    );
  });

  Future<Outcome<CodeSent>> resendCode(String challengeId) => attempt(() async {
    final CodeSent sent = CodeSent.fromJson(
      await _core.post('/auth/code/resend/', <String, String>{'challenge_id': challengeId}),
    );
    if (_pending?.id == challengeId) {
      _pending = sent;
    }
    return sent;
  });

  /// Whether a username is free, or null when the server could not be asked.
  Future<bool?> usernameAvailable(String username) async {
    final Outcome<Json> r = await attempt(
      () => _core.get('/auth/username/', <String, String>{'username': username.trim()}),
    );
    return r.value?.flag('available');
  }

  // -------------------------------------------------------------- recovery --

  Future<Outcome<CodeSent>> startReset(String identifier) => attempt(
    () async => CodeSent.fromJson(
      await _core.post('/auth/password/reset/', <String, String>{'identifier': identifier.trim()}),
    ),
  );

  Future<Outcome<void>> checkResetCode(String challengeId, String code) => attempt(
    () => _core.post('/auth/password/reset/check/', <String, String>{
      'challenge_id': challengeId,
      'code': code,
    }),
  );

  Future<Outcome<void>> finishReset({
    required String challengeId,
    required String code,
    required String newPassword,
  }) => attempt(
    () => _core.post('/auth/password/reset/finish/', <String, String>{
      'challenge_id': challengeId,
      'code': code,
      'new_password': newPassword,
    }),
  );

  Future<Outcome<void>> changePassword(String current, String next) =>
      attempt(() => _core.post('/auth/password/change/', <String, String>{'current': current, 'new': next}));

  // ------------------------------------------------------------ the account --

  Future<Outcome<void>> _patch(Json changes) => attempt(() async {
    final Json answer = await _core.patch('/me/', changes);
    _account = accountFromJson(answer.object('me') ?? const <String, dynamic>{});
    notifyListeners();
  });

  /// Saves the football profile. Only the fields that are given change;
  /// [finish] also ends the one-time profile step after signing up.
  Future<Outcome<void>> saveProfile({
    String? name,
    String? nameEn,
    String? username,
    String? bio,
    String? cityId,
    String? districtId,
    PlayPosition? position,
    PreferredFoot? foot,
    PlayerLevel? level,
    int? number,
    bool? lookingForTeam,
    bool finish = false,
  }) => _patch(<String, dynamic>{
    'name': ?name?.trim(),
    'name_en': ?nameEn?.trim(),
    'username': ?username?.trim(),
    'bio': ?bio?.trim(),
    'city_id': ?cityId,
    if (cityId != null) 'district_id': districtId,
    'position': ?position?.name,
    'foot': ?foot?.name,
    'level': ?level?.name,
    'number': ?number,
    'looking_for_team': ?lookingForTeam,
    if (finish) 'finish_profile': true,
  });

  /// "Later": the server makes up a username.
  Future<Outcome<void>> skipProfile() => _patch(const <String, dynamic>{'finish_profile': true});

  /// A new photo, or none.
  Future<Outcome<void>> changePhoto(OutgoingFile? file, {void Function(double part)? onProgress}) =>
      attempt(() async {
        final String? id = file == null ? null : await _core.upload(file, onProgress: onProgress);
        final Outcome<void> r = await _patch(<String, dynamic>{'avatar_id': id});
        if (!r.ok) {
          throw r.failure!;
        }
      });

  /// Flips a privacy or alert switch. It moves at once and goes back if the
  /// server could not save it.
  Future<void> changeSettings(AccountSettings next, Json changes) async {
    final OwnAccount? before = _account;
    if (before == null) {
      return;
    }
    _account = before.withSettings(next);
    notifyListeners();
    final Outcome<void> r = await _patch(changes);
    if (!r.ok) {
      _account = before;
      notifyListeners();
      _core.report(r.failure!);
    }
  }

  /// Tells the server the language of push alerts.
  Future<void> rememberLanguage(String code) async {
    if (isSignedIn) {
      await _patch(<String, dynamic>{'language': code});
    }
  }

  Future<Outcome<void>> closeAccount(String password) => attempt(() async {
    await _core.post('/me/close/', <String, String>{'password': password});
    await _leave();
  });

  // --------------------------------------------------------------- devices --

  final Load sessionsLoad = Load();
  List<AuthSession> sessions = const <AuthSession>[];

  Future<void> loadSessions() => sessionsLoad.run(() async {
    final Json answer = await _core.get('/auth/sessions/');
    sessions = <AuthSession>[for (final Json j in answer.objects('sessions')) sessionFromJson(j)]
      ..sort(
        (AuthSession a, AuthSession b) =>
            a.current != b.current ? (a.current ? -1 : 1) : b.lastActive.compareTo(a.lastActive),
      );
  }, notifyListeners);

  Future<Outcome<void>> revokeSession(String id) => attempt(() async {
    await _core.delete('/auth/sessions/$id/');
    await loadSessions();
  });

  Future<Outcome<void>> revokeOtherSessions() => attempt(() async {
    await _core.delete('/auth/sessions/');
    await loadSessions();
  });

  // ----------------------------------------------------------------- setup --

  final Load setupLoad = Load();
  AppRules rules = const AppRules();

  /// The cities and the rules the app shows. Asked once, before signing in.
  Future<void> loadSetup() async {
    if (setupLoad.ready) {
      return;
    }
    await setupLoad.run(() async {
      final Json answer = await _core.get('/setup/');
      libyaOffset = Duration(minutes: answer.wholeOrNull('utc_offset_minutes') ?? 120);
      _core.directory.cities = answer.objects('cities').map(cityFromJson).toList();
      rules = AppRules.fromJson(answer);
    }, notifyListeners);
  }
}

/// A ready-made account of the sample data, offered while developing.
class DemoAccount {
  const DemoAccount({
    required this.role,
    required this.name,
    required this.identifier,
    required this.password,
  });

  final AccountRole role;
  final Bi name;
  final String identifier;
  final String password;
}

/// The rules the server enforces and the app explains.
class AppRules {
  const AppRules({
    this.daysAhead = 14,
    this.fullRefundHours = 6,
    this.topUpLeast = 5,
    this.topUpMost = 2000,
    this.cards = true,
    this.sandboxPayments = false,
    this.demo = const <DemoAccount>[],
  });

  factory AppRules.fromJson(Json j) {
    final Json booking = j.object('booking') ?? const <String, dynamic>{};
    final Json payments = j.object('payments') ?? const <String, dynamic>{};
    return AppRules(
      daysAhead: booking.wholeOrNull('days_ahead') ?? 14,
      fullRefundHours: booking.wholeOrNull('full_refund_hours') ?? 6,
      topUpLeast: payments.wholeOrNull('top_up_least') ?? 5,
      topUpMost: payments.wholeOrNull('top_up_most') ?? 2000,
      cards: payments['cards'] != false,
      sandboxPayments: payments.flag('sandbox'),
      demo: <DemoAccount>[
        for (final Json d in j.objects('demo'))
          DemoAccount(
            role: d.named('role', AccountRole.values, AccountRole.player),
            name: Bi(d.text('name'), d.textOrNull('name_en') ?? d.text('name')),
            identifier: d.text('identifier'),
            password: d.text('password'),
          ),
      ],
    );
  }

  final int daysAhead;
  final int fullRefundHours;
  final int topUpLeast;
  final int topUpMost;

  /// Whether a payment company is connected. Without one the app offers the
  /// wallet and cash only, and the wallet is filled at the team's desk.
  final bool cards;

  /// Payments go to a pretend company; no real card is charged.
  final bool sandboxPayments;

  /// Only a server in test mode with the sample data sends any.
  final List<DemoAccount> demo;
}
