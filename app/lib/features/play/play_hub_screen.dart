import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/features/play/matches/matches_tab.dart';
import 'package:ajdabiya_play/features/play/play_attention.dart';
import 'package:ajdabiya_play/features/play/teams/teams_tab.dart';
import 'package:ajdabiya_play/features/play/tournaments/tournaments_tab.dart';
import 'package:ajdabiya_play/features/play/venues/venues_tab.dart';
import 'package:ajdabiya_play/features/profile/own_profile_widgets.dart' show runsPitches;

const List<int> _kSections = <int>[
  PlaySection.venues,
  PlaySection.matches,
  PlaySection.teams,
  PlaySection.tournaments,
];

/// The Play tab: pitches to book, matches to join, teams and tournaments.
/// Sections are built the first time they are opened and then kept, so a
/// search or a filter survives a trip to another section.
class PlayHubScreen extends StatefulWidget {
  const PlayHubScreen({super.key});

  @override
  State<PlayHubScreen> createState() => _PlayHubScreenState();
}

class _PlayHubScreenState extends State<PlayHubScreen> {
  final Set<int> _built = <int>{PlaySection.venues};

  Widget _page(int section) => switch (section) {
    PlaySection.venues => const VenuesTab(),
    PlaySection.matches => const MatchesTab(),
    PlaySection.teams => const TeamsTab(),
    _ => const TournamentsTab(),
  };

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Scaffold(
      appBar: UiAppBar(
        title: context.t('العب', 'Play'),
        actions: <Widget>[
          Watch(
            on: <Listenable>[app.auth, app.directory],
            builder: (BuildContext context) => app.auth.isSignedIn && runsPitches(app.auth.me)
                ? UiIconButton(
                    icon: Icons.stadium_outlined,
                    tooltip: context.t('إدارة ملاعبي', 'My pitches'),
                    onPressed: () => openMyPitches(context),
                  )
                : const SizedBox.shrink(),
          ),
          UiIconButton(
            icon: Icons.event_available_outlined,
            tooltip: context.t('حجوزاتي', 'My bookings'),
            onPressed: () => openMyBookings(context),
          ),
          UiIconButton(
            icon: Icons.account_balance_wallet_outlined,
            tooltip: context.t('المحفظة', 'Wallet'),
            onPressed: () => openWallet(context),
          ),
        ],
      ),
      body: Watch(
        on: <Listenable>[app.playSection, app.matches, app.teams, app.auth],
        builder: (BuildContext context) {
          final int section = app.playSection.value;
          _built.add(section);
          return UiMaxWidth(
            maxWidth: 720,
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: _SectionBar(
                    selected: section,
                    attention: PlayAttention.of(app),
                    onChanged: (int s) => app.playSection.value = s,
                  ),
                ),
                Expanded(
                  child: IndexedStack(
                    index: _kSections.indexOf(section),
                    children: <Widget>[
                      for (final int s in _kSections) _built.contains(s) ? _page(s) : const SizedBox.shrink(),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Four sections as icon tiles: lighter than the segmented tabs that some of
/// the sections have inside them.
class _SectionBar extends StatelessWidget {
  const _SectionBar({required this.selected, required this.attention, required this.onChanged});

  final int selected;
  final PlayAttention attention;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (int i = 0; i < _kSections.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _SectionTile(
              section: _kSections[i],
              selected: _kSections[i] == selected,
              count: switch (_kSections[i]) {
                PlaySection.matches => attention.matches,
                PlaySection.teams => attention.teams,
                _ => 0,
              },
              onTap: () => onChanged(_kSections[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _SectionTile extends StatelessWidget {
  const _SectionTile({
    required this.section,
    required this.selected,
    required this.count,
    required this.onTap,
  });

  final int section;
  final bool selected;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final (IconData, IconData, String) look = switch (section) {
      PlaySection.venues => (Icons.stadium_outlined, Icons.stadium_rounded, context.t('الملاعب', 'Pitches')),
      PlaySection.matches => (
        Icons.sports_soccer_outlined,
        Icons.sports_soccer_rounded,
        context.t('المباريات', 'Matches'),
      ),
      PlaySection.teams => (Icons.shield_outlined, Icons.shield_rounded, context.t('الفرق', 'Teams')),
      _ => (Icons.emoji_events_outlined, Icons.emoji_events_rounded, context.t('البطولات', 'Tournaments')),
    };
    return UiPressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: count > 0 ? '${look.$3} ($count)' : look.$3,
      builder: (BuildContext context, Set<WidgetState> states) {
        final bool focused = states.contains(WidgetState.focused);
        final Color ink = selected ? p.foreground : p.mutedForeground;
        return AnimatedContainer(
          duration: UiMotion.base,
          curve: UiMotion.curve,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? p.muted : UiPalette.transparent,
            borderRadius: UiRadius.rLg,
            border: Border.all(color: selected ? p.borderStrong : UiPalette.transparent),
            boxShadow: focused ? p.focusRing() : const <BoxShadow>[],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Icon(selected ? look.$2 : look.$1, size: 24, color: selected ? p.primaryInk : ink),
                  if (count > 0)
                    PositionedDirectional(
                      top: -6,
                      end: -12,
                      child: UiBadge('$count', variant: UiBadgeVariant.destructive, dense: true),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                look.$3,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tLabel.copyWith(
                  fontSize: 12,
                  color: ink,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
