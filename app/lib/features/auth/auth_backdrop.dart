import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_palette.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/shared/widgets/brand_mark.dart';
import 'package:ajdabiya_play/shared/widgets/pitch_art.dart';
import 'package:ajdabiya_play/shared/widgets/wordmark.dart';

/// Two faint brand glows (purple top corner, orange bottom corner) behind the
/// sign-in screens, so the forms sit on a calm ground that is still AjdabiyaPlay.
class AuthBackdrop extends StatelessWidget {
  const AuthBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final double glow = p.dark ? 0.20 : 0.09;
    return ColoredBox(
      color: p.background,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(1.0, -1.1),
                    radius: 0.9,
                    colors: <Color>[
                      AppPalette.purple.withValues(alpha: glow),
                      AppPalette.purple.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-1.0, 1.15),
                    radius: 0.8,
                    colors: <Color>[
                      AppPalette.orange.withValues(alpha: glow * 0.7),
                      AppPalette.orange.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _Feature {
  const _Feature(this.icon, this.titleAr, this.titleEn, this.textAr, this.textEn);

  final IconData icon;
  final String titleAr;
  final String titleEn;
  final String textAr;
  final String textEn;
}

const List<_Feature> _features = <_Feature>[
  _Feature(
    Icons.event_available_rounded,
    'احجز ملعبك في ثوانٍ',
    'Book a pitch in seconds',
    'مواعيد مباشرة بلا حجز مزدوج',
    'Live slots, never double-booked',
  ),
  _Feature(
    Icons.groups_rounded,
    'كوّن فريقك وتحدَّ الآخرين',
    'Build a team, take on others',
    'تحديات ومباريات ونتائج موثّقة',
    'Challenges, matches, verified results',
  ),
  _Feature(
    Icons.emoji_events_rounded,
    'بطولات وترتيب وإحصائيات',
    'Tournaments, tables and stats',
    'جداول وهدّافون وملف لاعب كامل',
    'Fixtures, scorers, a full player card',
  ),
  _Feature(
    Icons.forum_rounded,
    'مجتمع كرة القدم في مدينتك',
    'The football scene in your city',
    'منشورات وقصص ورسائل بين اللاعبين',
    'Posts, stories and chat between players',
  ),
];

/// The brand panel next to the form on wide screens: a night pitch, the
/// wordmark and what the app does. Always dark, like a photo, in both themes.
class AuthShowcase extends StatelessWidget {
  const AuthShowcase({super.key});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: UiRadius.rXxl,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const PitchArt(style: PitchStyle.night),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[Color(0x55000000), Color(0xF2000000)],
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.9, -0.95),
                    radius: 0.9,
                    colors: <Color>[
                      AppPalette.magenta.withValues(alpha: 0.34),
                      AppPalette.magenta.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              final double h = box.maxHeight;
              final int shown = h >= 780 ? 4 : (h >= 640 ? 3 : (h >= 540 ? 2 : 0));
              return Padding(
                padding: const EdgeInsets.all(40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Row(
                      children: <Widget>[
                        BrandMark(size: 48, borderColor: Color(0x33FFFFFF)),
                        SizedBox(width: 12),
                        Wordmark(fontSize: 28, color: AppPalette.white),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      context.t(
                        'كرة القدم في أجدابيا،\nفي مكان واحد',
                        'Football in Ajdabiya,\nall in one place',
                      ),
                      style: context.tH1.copyWith(color: AppPalette.white, height: 1.3),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.t(
                        'لاعبون وفرق وملاعب وبطولات، ومجتمع يجمعهم.',
                        'Players, teams, pitches and tournaments, with a community around them.',
                      ),
                      style: context.tBodyLg.copyWith(color: const Color(0xCCFFFFFF)),
                    ),
                    if (shown > 0) const SizedBox(height: 28),
                    for (final _Feature f in _features.take(shown))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: const Color(0x1FFFFFFF),
                                borderRadius: UiRadius.rLg,
                                border: Border.all(color: const Color(0x33FFFFFF)),
                              ),
                              child: Icon(f.icon, size: 20, color: AppPalette.white),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    context.t(f.titleAr, f.titleEn),
                                    style: context.tLabel.copyWith(color: AppPalette.white),
                                  ),
                                  Text(
                                    context.t(f.textAr, f.textEn),
                                    style: context.tSmall.copyWith(color: const Color(0xB3FFFFFF)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
