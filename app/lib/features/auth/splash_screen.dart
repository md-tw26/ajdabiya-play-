import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_palette.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/features/auth/auth_backdrop.dart';
import 'package:ajdabiya_play/shared/widgets/after_a_while.dart';
import 'package:ajdabiya_play/shared/widgets/brand_mark.dart';
import 'package:ajdabiya_play/shared/widgets/wordmark.dart';

/// The first second: the mark, the wordmark and a thin gradient bar while the
/// app checks for a saved session.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final bool still = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: p.background,
      body: AuthBackdrop(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              const Spacer(flex: 5),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: still ? 1 : 0, end: 1),
                duration: still ? Duration.zero : const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (BuildContext context, double v, Widget? child) => Opacity(
                  opacity: v,
                  child: Transform.scale(scale: 0.85 + 0.15 * v, child: child),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(104 * 0.28),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: AppPalette.magenta.withValues(alpha: 0.35),
                            blurRadius: 48,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: BrandMark(size: 104, borderColor: p.borderStrong),
                    ),
                    const SizedBox(height: 24),
                    const Wordmark(fontSize: 40),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        context.t('ملعبك ومجتمعك في مكان واحد', 'Your pitch and your people, in one place'),
                        style: context.tMuted,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(flex: 4),
              SizedBox(
                width: 160,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: still ? 1 : 0, end: 1),
                  duration: still ? Duration.zero : const Duration(milliseconds: 1500),
                  curve: Curves.easeInOutCubic,
                  builder: (BuildContext context, double v, Widget? _) =>
                      UiProgress(value: v, height: 4, gradient: true),
                ),
              ),
              SizedBox(
                height: 64,
                child: AfterAWhile(
                  child: Center(
                    child: Text(
                      context.t(
                        'نوقظ الخادم… قد يستغرق هذا دقيقة',
                        'Waking the server… this can take a minute',
                      ),
                      style: context.tMutedSm,
                    ),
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
