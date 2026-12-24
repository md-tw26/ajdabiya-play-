import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/app_palette.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/theme/widgets/brand_gradient.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/features/auth/auth_backdrop.dart';
import 'package:ajdabiya_play/shared/widgets/app_toggles.dart';
import 'package:ajdabiya_play/shared/widgets/pitch_art.dart';
import 'package:ajdabiya_play/shared/widgets/team_crest.dart';
import 'package:ajdabiya_play/shared/widgets/wordmark.dart';

/// A three-page tour: pitches, teams, community. Opened from the sign-in
/// screen; "Start" and "Skip" both go back to it.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const int _pages = 3;
  final PageController _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_page >= _pages - 1) {
      Navigator.of(context).maybePop();
      return;
    }
    _controller.nextPage(duration: UiMotion.slow, curve: UiMotion.curve);
  }

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final bool last = _page == _pages - 1;
    final List<(Widget, String, String)> pages = <(Widget, String, String)>[
      (
        const _BookingArt(),
        context.t('احجز ملعبك في ثوانٍ', 'Book a pitch in seconds'),
        context.t(
          'شاهد المواعيد المتاحة في ملاعب أجدابيا، واحجز بضغطة، دون حجز مزدوج.',
          'See free slots at pitches around Ajdabiya and book in a tap, never double-booked.',
        ),
      ),
      (
        const _TeamsArt(),
        context.t('كوّن فريقك وتحدَّ الآخرين', 'Build a team, take on others'),
        context.t(
          'ادعُ لاعبيك، أرسل التحديات، وسجّل النتائج لتظهر في الترتيب.',
          'Invite your players, send challenges and log results to climb the table.',
        ),
      ),
      (
        const _CommunityArt(),
        context.t('مجتمع كرة القدم في مدينتك', 'The football scene in your city'),
        context.t(
          'انشر لحظاتك، تابع اللاعبين، وراسلهم لترتيب المباراة القادمة.',
          'Share your moments, follow players and message them to set up the next game.',
        ),
      ),
    ];
    return Scaffold(
      backgroundColor: p.background,
      body: AuthBackdrop(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
                    child: Row(
                      children: <Widget>[
                        const Wordmark(fontSize: 20),
                        const Spacer(),
                        const LanguageToggle(compact: true),
                        UiButton(
                          label: context.t('تخطي', 'Skip'),
                          variant: UiButtonVariant.ghost,
                          size: UiButtonSize.sm,
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView(
                      controller: _controller,
                      onPageChanged: (int i) => setState(() => _page = i),
                      children: <Widget>[
                        for (final (Widget, String, String) page in pages)
                          _Page(art: page.$1, title: page.$2, text: page.$3),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                    child: Column(
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            for (int i = 0; i < _pages; i++)
                              AnimatedContainer(
                                duration: UiMotion.base,
                                curve: UiMotion.curve,
                                width: i == _page ? 24 : 8,
                                height: 8,
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(4),
                                  gradient: i == _page ? AppGradients.action : null,
                                  color: i == _page ? null : p.borderStrong,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        UiButton(
                          label: last ? context.t('ابدأ الآن', 'Get started') : context.t('التالي', 'Next'),
                          trailingIcon: last ? null : Icons.arrow_forward_rounded,
                          variant: UiButtonVariant.gradient,
                          size: UiButtonSize.lg,
                          expand: true,
                          onPressed: _next,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.art, required this.title, required this.text});

  final Widget art;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: <Widget>[
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(width: 300, height: 280, child: art),
              ),
            ),
          ),
          Text(title, style: context.tH2, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(text, style: context.tMuted, textAlign: TextAlign.center),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// A pitch card with its free times: what "book in seconds" looks like.
class _BookingArt extends StatelessWidget {
  const _BookingArt();

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Align(
          child: Container(
            width: 280,
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: UiRadius.rXxl,
              border: Border.all(color: p.border),
              boxShadow: p.shadowLg,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const SizedBox(height: 104, child: PitchArt()),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(context.t('ملعب خماسي', '5-a-side pitch'), style: context.tLabel),
                          ),
                          UiBadge(context.t('متاح الليلة', 'Free tonight'), variant: UiBadgeVariant.success),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          for (final (String, bool) slot in <(String, bool)>[
                            ('18:00', false),
                            ('19:30', true),
                            ('21:00', false),
                          ])
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsetsDirectional.only(end: 6),
                                child: _SlotChip(label: slot.$1, selected: slot.$2),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        PositionedDirectional(
          end: 4,
          top: 14,
          child: Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppGradients.action),
            child: const Icon(Icons.check_rounded, color: AppPalette.white),
          ),
        ),
      ],
    );
  }
}

class _SlotChip extends StatelessWidget {
  const _SlotChip({required this.label, required this.selected});

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Container(
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: selected ? AppGradients.action : null,
        borderRadius: UiRadius.rMd,
        border: selected ? null : Border.all(color: p.input),
      ),
      child: Text(
        label,
        style: context.tLabel.copyWith(color: selected ? AppGradients.onAction : p.foreground),
      ),
    );
  }
}

/// Two crests and a challenge between them.
class _TeamsArt extends StatelessWidget {
  const _TeamsArt();

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Center(
      child: Container(
        width: 290,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: UiRadius.rXxl,
          border: Border.all(color: p.border),
          boxShadow: p.shadowLg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            UiBadge(
              context.t('تحدٍّ جديد', 'New challenge'),
              variant: UiBadgeVariant.brand,
              icon: Icons.bolt_rounded,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: <Widget>[
                Column(
                  children: <Widget>[
                    const TeamCrest(initial: 'أ', color: AppPalette.purple, size: 64),
                    const SizedBox(height: 8),
                    Text(context.t('الأخضر', 'Greens'), style: context.tLabel),
                  ],
                ),
                const GradientMask(
                  child: Text(
                    'VS',
                    style: TextStyle(
                      fontFamily: 'Wordmark',
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w900,
                      fontSize: 28,
                      color: AppPalette.white,
                    ),
                  ),
                ),
                Column(
                  children: <Widget>[
                    const TeamCrest(initial: 'ص', color: AppPalette.orange, size: 64),
                    const SizedBox(height: 8),
                    Text(context.t('الصقور', 'Falcons'), style: context.tLabel),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(Icons.event_rounded, size: 16, color: p.mutedForeground),
                const SizedBox(width: 6),
                Text(context.t('الخميس 21:00', 'Thu 21:00'), style: context.tMutedSm),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A row of story rings over a post.
class _CommunityArt extends StatelessWidget {
  const _CommunityArt();

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    const List<String> names = <String>['أحمد', 'Sami', 'خالد', 'Omar'];
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            for (int i = 0; i < names.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: StoryRing(
                  size: 58,
                  seen: i == 3,
                  child: UiAvatar(name: names[i], size: 48),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          width: 290,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: UiRadius.rXxl,
            border: Border.all(color: p.border),
            boxShadow: p.shadowLg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const UiAvatar(name: 'أحمد', size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(context.t('أحمد', 'Ahmed'), style: context.tLabel),
                        Text(context.t('منذ 5 د', '5m ago'), style: context.tMutedSm),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                context.t(
                  'فزنا الليلة 3-2 في آخر دقيقة! من يلعب الخميس؟',
                  'We won 3-2 in the last minute! Who is playing Thursday?',
                ),
                style: context.tBody,
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Icon(Icons.favorite_rounded, size: 18, color: context.appColors.like),
                  const SizedBox(width: 4),
                  Text('48', style: context.tMutedSm),
                  const SizedBox(width: 16),
                  Icon(Icons.mode_comment_outlined, size: 18, color: p.mutedForeground),
                  const SizedBox(width: 4),
                  Text('12', style: context.tMutedSm),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
