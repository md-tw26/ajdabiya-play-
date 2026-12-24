import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/features/auth/auth_backdrop.dart';
import 'package:ajdabiya_play/features/auth/server_sheet.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/shared/widgets/wordmark.dart';

/// This phone is signed in, but the server did not answer when the app
/// started. The session is kept; the person tries again.
class OfflineScreen extends StatelessWidget {
  const OfflineScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Scaffold(
      backgroundColor: context.ui.background,
      body: AuthBackdrop(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              const SizedBox(height: 32),
              const Wordmark(fontSize: 32),
              Expanded(
                child: FailureView(
                  failure: const ApiFailure(ApiFailure.offline),
                  retry: app.start,
                  extra: Column(
                    children: <Widget>[
                      if (app.address.editable)
                        UiButton(
                          label: context.t('عنوان الخادم', 'Server address'),
                          variant: UiButtonVariant.link,
                          onPressed: () => unawaited(showServerSheet(context)),
                        ),
                      UiButton(
                        label: context.t('تسجيل الخروج', 'Sign out'),
                        variant: UiButtonVariant.ghost,
                        size: UiButtonSize.sm,
                        onPressed: () => unawaited(app.auth.signOut()),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
