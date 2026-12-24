import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/explore/media_grid.dart';
import 'package:ajdabiya_play/features/explore/result_tiles.dart';
import 'package:ajdabiya_play/features/explore/search_filters_sheet.dart';
import 'package:ajdabiya_play/features/home/discovery_widgets.dart';
import 'package:ajdabiya_play/shared/venue_text.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/shared/widgets/media_view.dart';
import 'package:ajdabiya_play/state/search_service.dart';

/// A ready-made search: what the quick chips apply.
class SearchPreset {
  const SearchPreset({
    required this.label,
    required this.icon,
    this.scope = SearchScope.all,
    this.filters = const SearchFilters(),
  });

  final String label;
  final IconData icon;
  final SearchScope scope;
  final SearchFilters filters;
}

List<SearchPreset> searchPresets(BuildContext context) => <SearchPreset>[
  SearchPreset(
    label: context.t('يبحثون عن فريق', 'Looking for a team'),
    icon: Icons.person_search_outlined,
    scope: SearchScope.players,
    filters: const SearchFilters(lookingForTeam: true),
  ),
  SearchPreset(
    label: context.t('حراس مرمى', 'Goalkeepers'),
    icon: Icons.sports_handball_outlined,
    scope: SearchScope.players,
    filters: const SearchFilters(position: PlayPosition.gk),
  ),
  SearchPreset(
    label: context.t('مهاجمون', 'Forwards'),
    icon: Icons.sports_soccer_outlined,
    scope: SearchScope.players,
    filters: const SearchFilters(position: PlayPosition.fwd),
  ),
  SearchPreset(
    label: context.t('ملاعب 5×5', '5v5 pitches'),
    icon: Icons.stadium_outlined,
    scope: SearchScope.venues,
    filters: const SearchFilters(venueType: VenueType.five),
  ),
  SearchPreset(
    label: context.t('ملاعب 7×7', '7v7 pitches'),
    icon: Icons.stadium_outlined,
    scope: SearchScope.venues,
    filters: const SearchFilters(venueType: VenueType.seven),
  ),
  SearchPreset(
    label: context.t('ملاعب اقتصادية', 'Budget pitches'),
    icon: Icons.savings_outlined,
    scope: SearchScope.venues,
    filters: SearchFilters(maxPrice: kPriceCeilings.first),
  ),
];

/// The Explore tab when nobody is searching: things to find and follow.
class ExploreBrowse extends StatelessWidget {
  const ExploreBrowse({super.key, required this.onPreset});

  final void Function(SearchPreset preset) onPreset;

  static void _openPlay(AppState app, int section) {
    app.playSection.value = section;
    app.tab.value = AppTab.play;
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final List<SearchPreset> presets = searchPresets(context);
    Future<void> refresh() => Future.wait(<Future<void>>[
      app.social.loadPopular(),
      app.social.loadTrending(),
      app.social.loadSuggested(),
      app.booking.loadVenues(),
      app.teams.loadTeams(),
      app.tournaments.loadAll(),
    ]);
    return LoadOnce(
      load: app.social.loadPopular,
      child: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(top: 4, bottom: 28),
          children: <Widget>[
            UiSectionHeader(
              title: context.t('بحث سريع', 'Quick searches'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final SearchPreset p in presets)
                    UiChip(label: p.label, icon: p.icon, selected: false, onTap: () => onPreset(p)),
                ],
              ),
            ),
            const _MediaGrid(),
            const SizedBox(height: 20),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: TrendingCard()),
            const _NearbyVenues(),
            const SizedBox(height: 18),
            const SuggestionsStrip(),
            Watch(
              on: <Listenable>[app.teams],
              builder: (BuildContext context) {
                final List<Team> teams = app.teams.recruiting().take(3).toList();
                if (teams.isEmpty) {
                  return const SizedBox.shrink();
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    UiSectionHeader(
                      title: context.t('فرق تبحث عن لاعبين', 'Teams looking for players'),
                      action: context.t('عرض الكل', 'See all'),
                      onAction: () => _openPlay(app, PlaySection.teams),
                    ),
                    for (final Team t in teams) TeamTile(team: t),
                  ],
                );
              },
            ),
            Watch(
              on: <Listenable>[app.tournaments],
              builder: (BuildContext context) {
                final List<Tournament> list = app.tournaments.all
                    .where(
                      (Tournament t) =>
                          t.status == TournamentStatus.registration || t.status == TournamentStatus.ongoing,
                    )
                    .take(2)
                    .toList();
                if (list.isEmpty) {
                  return const SizedBox.shrink();
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    UiSectionHeader(
                      title: context.t('بطولات', 'Tournaments'),
                      action: context.t('عرض الكل', 'See all'),
                      onAction: () => _openPlay(app, PlaySection.tournaments),
                    ),
                    for (final Tournament t in list) TournamentTile(tournament: t),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Nine of the most liked photos and clips, in a grid. Tap one to open it.
class _MediaGrid extends StatelessWidget {
  const _MediaGrid();

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.social],
      builder: (BuildContext context) {
        final List<Post> top = app.social.popular;
        if (top.length < 3) {
          return const SizedBox.shrink();
        }
        final int rows = top.length ~/ 3;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            UiSectionHeader(
              title: context.t('الأكثر تفاعلاً', 'Popular now'),
              subtitle: context.t('صور ومقاطع من اللاعبين', 'Photos and clips from players'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ClipRRect(
                borderRadius: UiRadius.rXl,
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: rows * 3,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 3,
                    crossAxisSpacing: 3,
                  ),
                  itemBuilder: (BuildContext context, int i) => MediaCell(post: top[i]),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _NearbyVenues extends StatelessWidget {
  const _NearbyVenues();

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.directory],
      builder: (BuildContext context) {
        final List<Venue> list = app.directory.venues.take(10).toList();
        if (list.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            UiSectionHeader(
              title: context.t('ملاعب في مدينتك', 'Pitches in town'),
              action: context.t('عرض الكل', 'See all'),
              onAction: () => ExploreBrowse._openPlay(app, PlaySection.venues),
            ),
            SizedBox(
              height: 232,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: list.length,
                separatorBuilder: (BuildContext context, int i) => const SizedBox(width: 12),
                itemBuilder: (BuildContext context, int i) => VenueCard(venue: list[i]),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A pitch as a card: picture, name, rating, distance and price.
class VenueCard extends StatelessWidget {
  const VenueCard({super.key, required this.venue, this.width = 236});

  final Venue venue;
  final double width;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final String name = context.bi(venue.name);
    return UiPressable(
      onTap: () => openVenue(context, venue.id),
      semanticLabel: name,
      builder: (BuildContext context, Set<WidgetState> s) => Container(
        width: width,
        decoration: BoxDecoration(
          color: s.contains(WidgetState.hovered) ? p.accent : p.card,
          borderRadius: UiRadius.rXl,
          border: Border.all(color: p.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AspectRatio(
              aspectRatio: 1.9,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  PitchPicture(venue),
                  PositionedDirectional(
                    top: 8,
                    start: 8,
                    child: UiBadge(venue.type.code, variant: UiBadgeVariant.secondary, dense: true),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    name,
                    style: context.tLabel.copyWith(fontWeight: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    venuePlace(context, venue),
                    style: context.tMutedSm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Icon(Icons.star_rounded, size: 16, color: context.appColors.rating),
                      const SizedBox(width: 3),
                      Text(venue.rating.toStringAsFixed(1), style: context.tLabel),
                      const Spacer(),
                      Text(
                        context.t(
                          '${context.fmtMoney(venue.pricePerHour)} / ساعة',
                          '${context.fmtMoney(venue.pricePerHour)} / hr',
                        ),
                        style: context.tLabel.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
