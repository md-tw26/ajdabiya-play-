import 'dart:ui' show PointerDeviceKind;

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/root_gate.dart';
import 'package:ajdabiya_play/core/theme/app_theme.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/state/app_settings.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;

/// Mouse and trackpad drag scroll lists and pages too (stories, chips, the
/// tour), as a finger does: needed on desktop and in the browser.
class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => <PointerDeviceKind>{
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}

class AjdabiyaPlayApp extends StatefulWidget {
  const AjdabiyaPlayApp({super.key});

  @override
  State<AjdabiyaPlayApp> createState() => _AjdabiyaPlayAppState();
}

class _AjdabiyaPlayAppState extends State<AjdabiyaPlayApp> {
  late final AppState _state = AppState();

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  Route<void> _gate() => MaterialPageRoute<void>(builder: (BuildContext _) => const RootGate());

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: ListenableBuilder(
        listenable: _state.settings,
        builder: (BuildContext context, Widget? child) {
          final AppSettings settings = _state.settings;
          return MaterialApp(
            navigatorKey: UiToast.navigatorKey,
            onGenerateTitle: (BuildContext context) => 'AjdabiyaPlay',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: settings.themeMode,
            locale: settings.locale,
            supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
            // Material's Arabic strings come from material_ui, the widgets
            // layer's (which also sets right-to-left) from flutter_localizations.
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            scrollBehavior: const _AppScrollBehavior(),
            // A very large system font would break tight rows; keep it readable.
            builder: (BuildContext context, Widget? child) =>
                MediaQuery.withClampedTextScaling(minScaleFactor: 0.9, maxScaleFactor: 1.25, child: child!),
            // Whatever address the phone starts the app with, it opens at the
            // gate. A shared link waits in AppState.link.
            onGenerateInitialRoutes: (String _) => <Route<void>>[_gate()],
            onGenerateRoute: (RouteSettings _) => _gate(),
          );
        },
      ),
    );
  }
}
