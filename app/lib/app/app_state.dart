import 'dart:async';

import 'package:ajdabiya_play/core/net/api_client.dart';
import 'package:ajdabiya_play/core/net/key_store.dart';
import 'package:ajdabiya_play/core/net/live_connection.dart';
import 'package:ajdabiya_play/core/net/server_address.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/data/logic/app_link.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/state/app_core.dart';
import 'package:ajdabiya_play/state/app_settings.dart';
import 'package:ajdabiya_play/state/auth_controller.dart';
import 'package:ajdabiya_play/state/booking_controller.dart';
import 'package:ajdabiya_play/state/chat_controller.dart';
import 'package:ajdabiya_play/state/directory.dart';
import 'package:ajdabiya_play/state/match_controller.dart';
import 'package:ajdabiya_play/state/notification_controller.dart';
import 'package:ajdabiya_play/state/pitch_manager.dart';
import 'package:ajdabiya_play/state/search_service.dart';
import 'package:ajdabiya_play/state/social_controller.dart';
import 'package:ajdabiya_play/state/support_controller.dart';
import 'package:ajdabiya_play/state/team_controller.dart';
import 'package:ajdabiya_play/state/tournament_controller.dart';
import 'package:ajdabiya_play/state/wallet_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Every controller the app uses, wired together once at start-up.
///
/// The controllers talk to the server through [core]; none of them holds
/// sample data. When someone signs in, [_welcome] asks for what the first
/// screens show; when they sign out, everything is forgotten.
class AppState with WidgetsBindingObserver {
  AppState({KeyStore keys = const SecureKeyStore()}) {
    api = ApiClient(address: address, store: keys);
    live = LiveConnection(api);
    core = AppCore(api: api, live: live, directory: directory);
    auth = AuthController(core);
    notifications = NotificationController(core);
    wallet = WalletController(core);
    social = SocialController(core);
    chat = ChatController(core);
    booking = BookingController(core, wallet);
    teams = TeamController(core);
    matches = MatchController(core, booking);
    tournaments = TournamentController(core);
    pitches = PitchManager(core);
    support = SupportController(core);
    search = SearchService(core, social, tournaments);
    auth.addListener(_onAuth);
    WidgetsBinding.instance.addObserver(this);
  }

  final ServerAddress address = ServerAddress();
  final AppSettings settings = AppSettings();
  final Directory directory = Directory();
  late final ApiClient api;
  late final LiveConnection live;
  late final AppCore core;

  late final AuthController auth;
  late final NotificationController notifications;
  late final WalletController wallet;
  late final SocialController social;
  late final ChatController chat;
  late final BookingController booking;
  late final TeamController teams;
  late final MatchController matches;
  late final TournamentController tournaments;
  late final PitchManager pitches;
  late final SupportController support;
  late final SearchService search;

  /// The selected tab of the main shell. Any screen can switch it:
  /// `context.app.tab.value = AppTab.messages`.
  final ValueNotifier<int> tab = ValueNotifier<int>(AppTab.home);

  /// The open section of the Play tab (pitches, matches, teams, tournaments).
  /// A notification can send the person straight to one:
  /// `context.app.playSection.value = PlaySection.teams`.
  final ValueNotifier<int> playSection = ValueNotifier<int>(PlaySection.venues);

  /// A shared link the phone opened the app with. It waits here until there is
  /// a signed-in (or guest) screen to open it on; the shell then takes it.
  final ValueNotifier<(LinkKind, String)?> link = ValueNotifier<(LinkKind, String)?>(
    readLink(WidgetsBinding.instance.platformDispatcher.defaultRouteName),
  );

  /// The same while the app is already open.
  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async {
    link.value = readLink('${routeInformation.uri}') ?? link.value;
    return true;
  }

  SharedPreferences? _store;
  AuthStatus _was = AuthStatus.booting;

  // -------------------------------------------------------------- starting --

  /// Reads what the phone remembers, then the server.
  Future<void> start() async {
    if (_store == null) {
      try {
        final SharedPreferences store = await SharedPreferences.getInstance();
        _store = store;
        settings.load(store);
        search.load(store);
        await address.load(store);
      } on Object catch (problem) {
        debugPrint('preferences: $problem'); // The defaults will do.
      }
    }
    unawaited(auth.loadSetup());
    await auth.boot();
  }

  /// Another server, typed while developing.
  Future<void> moveTo(String base) async {
    final SharedPreferences store = _store ??= await SharedPreferences.getInstance();
    await address.change(store, base);
    auth.setupLoad.reset();
    await start();
  }

  void _onAuth() {
    if (auth.status == _was) {
      return;
    }
    _was = auth.status;
    switch (_was) {
      case AuthStatus.signedIn || AuthStatus.guest:
        tab.value = AppTab.home;
        unawaited(_welcome());
      case AuthStatus.signedOut:
        _forget();
      case AuthStatus.booting || AuthStatus.unreachable:
        break;
    }
  }

  /// First what the home screen shows, then the rest, so a slow connection
  /// spends its first seconds on what the person is looking at.
  Future<void> _welcome() async {
    await Future.wait(<Future<void>>[
      auth.loadSetup(),
      social.load(social.home(FeedFilter.all)),
      social.loadStories(),
      chat.loadInbox(),
      notifications.load(),
    ]);
    if (!auth.isSignedIn && !auth.isGuest) {
      return;
    }
    await Future.wait(<Future<void>>[
      booking.loadVenues(),
      booking.loadHours(),
      booking.loadMine(),
      matches.loadMatches(),
      matches.loadChallenges(),
      teams.loadTeams(),
      teams.loadRequests(),
      tournaments.loadAll(),
      wallet.load(),
      social.loadSuggested(),
      social.loadTrending(),
      if (auth.isSignedIn) social.loadBlocked(),
      if (<AccountRole>{AccountRole.venueOwner, AccountRole.venueEmployee}.contains(auth.me.role))
        pitches.loadPitches(),
    ]);
  }

  void _forget() {
    social.reset();
    chat.reset();
    notifications.reset();
    wallet.reset();
    booking.reset();
    teams.reset();
    matches.reset();
    tournaments.reset();
    pitches.reset();
    support.reset();
    directory.clear();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      live.wake();
    }
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    auth.removeListener(_onAuth);
    for (final ChangeNotifier c in <ChangeNotifier>[
      auth,
      notifications,
      wallet,
      social,
      chat,
      booking,
      teams,
      matches,
      tournaments,
      pitches,
      support,
      search,
      settings,
      directory,
      tab,
      playSection,
    ]) {
      c.dispose();
    }
    core.dispose();
    live.dispose();
  }
}

/// The five tabs of the main shell, in order.
abstract final class AppTab {
  static const int home = 0;
  static const int explore = 1;
  static const int play = 2;
  static const int messages = 3;
  static const int profile = 4;
}

/// The sections of the Play tab, in order.
abstract final class PlaySection {
  static const int venues = 0;
  static const int matches = 1;
  static const int teams = 2;
  static const int tournaments = 3;
}

/// Makes [AppState] reachable from any screen: `context.app.social`.
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.state, required super.child});

  final AppState state;

  static AppState of(BuildContext context) {
    final AppScope? scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope above this context.');
    return scope!.state;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => state != oldWidget.state;
}

extension AppContext on BuildContext {
  AppState get app => AppScope.of(this);
}
