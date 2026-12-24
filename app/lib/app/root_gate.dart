import 'dart:async';

import 'package:ajdabiya_play/app/app_shell.dart';
import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/features/auth/complete_profile_screen.dart';
import 'package:ajdabiya_play/features/auth/login_screen.dart';
import 'package:ajdabiya_play/features/auth/offline_screen.dart';
import 'package:ajdabiya_play/features/auth/splash_screen.dart';
import 'package:ajdabiya_play/state/auth_controller.dart';

/// Decides what the person sees from who they are: the splash while the app
/// starts, the sign-in screen, the one-time football profile, or the app.
///
/// When that answer changes (signed in, signed out, profile done) every
/// screen pushed on top (sign-up steps, settings…) is popped, so nobody is
/// left on a page that belongs to the previous state.
class RootGate extends StatefulWidget {
  const RootGate({super.key});

  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> {
  late final AuthController _auth;
  AuthStatus _lastStatus = AuthStatus.booting;
  String _lastUser = '';
  bool _lastNeedsProfile = false;

  @override
  void initState() {
    super.initState();
    _auth = context.app.auth;
    _lastStatus = _auth.status;
    _lastUser = _auth.myId;
    _lastNeedsProfile = _auth.needsProfile;
    _auth.addListener(_onAuth);
    unawaited(context.app.start());
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuth);
    super.dispose();
  }

  void _onAuth() {
    final bool changed =
        _auth.status != _lastStatus || _auth.myId != _lastUser || _auth.needsProfile != _lastNeedsProfile;
    _lastStatus = _auth.status;
    _lastUser = _auth.myId;
    _lastNeedsProfile = _auth.needsProfile;
    if (!changed || _auth.status == AuthStatus.booting) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Watch(
      on: <Listenable>[_auth],
      builder: (BuildContext context) {
        final (Widget, String) page = switch (_auth.status) {
          AuthStatus.booting => (const SplashScreen(), 'splash'),
          AuthStatus.unreachable => (const OfflineScreen(), 'offline'),
          AuthStatus.signedOut => (const LoginScreen(), 'login'),
          AuthStatus.guest => (const AppShell(), 'guest'),
          AuthStatus.signedIn =>
            _auth.needsProfile
                ? (const CompleteProfileScreen(), 'profile:${_auth.myId}')
                : (const AppShell(), 'app:${_auth.myId}'),
        };
        return AnimatedSwitcher(
          duration: UiMotion.slow,
          child: KeyedSubtree(key: ValueKey<String>(page.$2), child: page.$1),
        );
      },
    );
  }
}
