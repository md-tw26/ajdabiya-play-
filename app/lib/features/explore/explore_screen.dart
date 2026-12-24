import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/explore/explore_browse.dart';
import 'package:ajdabiya_play/features/explore/result_tiles.dart';
import 'package:ajdabiya_play/features/explore/search_filters_sheet.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:ajdabiya_play/state/search_service.dart';
import 'package:ajdabiya_play/state/social_controller.dart' show TrendingTag;

/// The second tab: search everything, or browse what is worth finding.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  /// How many of each kind the "All" tab shows before "See all".
  static const int _preview = 3;

  final TextEditingController _q = TextEditingController();
  final FocusNode _focus = FocusNode();
  Timer? _debounce;
  String _query = '';
  SearchScope _scope = SearchScope.all;
  SearchFilters _filters = const SearchFilters();

  /// The last answer; it stays on the screen while a newer one is on its way.
  SearchResults? _found;
  ApiFailure? _failure;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    _q.addListener(_onTyping);
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _searching => _focus.hasFocus || _query.isNotEmpty || _filters.active || _scope != SearchScope.all;

  void _onTyping() {
    setState(() {});
    _debounce?.cancel();
    if (_q.text.trim() == _query) {
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 280), () {
      if (mounted) {
        setState(() => _query = _q.text.trim());
        unawaited(_ask());
      }
    });
  }

  /// Everything is asked for at once, so the tabs can show their counts and
  /// switching between them is instant.
  Future<void> _ask() async {
    if (_query.isEmpty && !_filters.active) {
      setState(() {
        _found = null;
        _failure = null;
        _asking = false;
      });
      return;
    }
    setState(() => _asking = true);
    final Outcome<SearchResults>? r = await context.app.search.run(_query, filters: _filters);
    if (r != null && mounted) {
      setState(() {
        _asking = false;
        _failure = r.failure;
        _found = r.value ?? _found;
      });
    }
  }

  void _setQuery(String text) {
    _q.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _debounce?.cancel();
    setState(() => _query = text.trim());
    unawaited(_ask());
  }

  void _cancel() {
    _debounce?.cancel();
    _q.clear();
    _focus.unfocus();
    setState(() {
      _query = '';
      _scope = SearchScope.all;
      _filters = const SearchFilters();
    });
    unawaited(_ask());
  }

  void _preset(SearchPreset p) {
    setState(() => _scope = p.scope);
    _filterBy(p.filters);
  }

  void _filterBy(SearchFilters next) {
    setState(() => _filters = next);
    unawaited(_ask());
  }

  void _remember() => context.app.search.remember(_query);

  Future<void> _openFilters() async {
    final SearchFilters? next = await showSearchFiltersSheet(context, _filters);
    if (next != null && mounted) {
      _filterBy(next);
    }
  }

  // ----------------------------------------------------------------- header --

  Widget _header(BuildContext context) {
    final UiPalette p = context.ui;
    final bool searching = _searching;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: UiTextField(
              controller: _q,
              focusNode: _focus,
              hint: context.t('ابحث عن لاعبين وفرق وملاعب…', 'Search players, teams, pitches…'),
              leading: const Icon(Icons.search_rounded),
              textInputAction: TextInputAction.search,
              onSubmitted: (String _) => _remember(),
              trailing: _q.text.isEmpty
                  ? null
                  : UiIconButton(
                      icon: Icons.close_rounded,
                      tooltip: context.t('مسح', 'Clear'),
                      size: UiButtonSize.sm,
                      onPressed: () => _setQuery(''),
                    ),
            ),
          ),
          const SizedBox(width: 4),
          UiIconButton(
            icon: Icons.tune_rounded,
            tooltip: context.t('تصفية', 'Filters'),
            showDot: _filters.active,
            iconColor: _filters.active ? p.primaryInk : null,
            onPressed: _openFilters,
          ),
          if (searching)
            UiButton(
              label: context.t('إلغاء', 'Cancel'),
              variant: UiButtonVariant.ghost,
              size: UiButtonSize.sm,
              onPressed: _cancel,
            ),
        ],
      ),
    );
  }

  /// The filters in force, each with a cross to drop it.
  Widget _activeFilters(BuildContext context) {
    if (!_filters.active) {
      return const SizedBox.shrink();
    }
    final List<(String, SearchFilters)> chips = <(String, SearchFilters)>[
      if (_filters.position != null)
        (
          context.bi(_filters.position!.label),
          SearchFilters(
            lookingForTeam: _filters.lookingForTeam,
            venueType: _filters.venueType,
            maxPrice: _filters.maxPrice,
          ),
        ),
      if (_filters.lookingForTeam)
        (
          context.t('يبحث عن فريق', 'Looking for a team'),
          SearchFilters(
            position: _filters.position,
            venueType: _filters.venueType,
            maxPrice: _filters.maxPrice,
          ),
        ),
      if (_filters.venueType != null)
        (
          _filters.venueType!.code,
          SearchFilters(
            position: _filters.position,
            lookingForTeam: _filters.lookingForTeam,
            maxPrice: _filters.maxPrice,
          ),
        ),
      if (_filters.maxPrice != null)
        (
          context.t(
            'حتى ${context.fmtMoney(_filters.maxPrice!)}',
            'Up to ${context.fmtMoney(_filters.maxPrice!)}',
          ),
          SearchFilters(
            position: _filters.position,
            lookingForTeam: _filters.lookingForTeam,
            venueType: _filters.venueType,
          ),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final (String label, SearchFilters without) in chips)
              UiChip(
                label: label,
                icon: Icons.close_rounded,
                selected: true,
                onTap: () => _filterBy(without),
              ),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------- search home ---

  Widget _searchHome(BuildContext context, AppState app) {
    final UiPalette p = context.ui;
    return Watch(
      on: <Listenable>[app.search, app.social],
      builder: (BuildContext context) {
        final List<String> recents = app.search.recents;
        final List<TrendingTag> tags = app.social.trending(limit: 8);
        return ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.only(bottom: 24),
          children: <Widget>[
            if (recents.isNotEmpty) ...<Widget>[
              UiSectionHeader(
                title: context.t('عمليات البحث الأخيرة', 'Recent searches'),
                action: context.t('مسح الكل', 'Clear all'),
                onAction: app.search.clearRecents,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              ),
              for (final String r in recents)
                UiPressable(
                  onTap: () => _setQuery(r),
                  semanticLabel: r,
                  builder: (BuildContext context, Set<WidgetState> s) => Container(
                    color: s.contains(WidgetState.hovered) ? p.accent : null,
                    padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.history_rounded, size: 20, color: p.mutedForeground),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(r, style: context.tBody, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        UiIconButton(
                          icon: Icons.close_rounded,
                          tooltip: context.t('إزالة', 'Remove'),
                          size: UiButtonSize.sm,
                          onPressed: () => app.search.forget(r),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            if (tags.isNotEmpty) ...<Widget>[
              UiSectionHeader(title: context.t('وسوم رائجة', 'Trending tags')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final TrendingTag t in tags)
                      UiChip(label: t.tag, selected: false, onTap: () => _setQuery(t.tag)),
                  ],
                ),
              ),
            ],
            UiSectionHeader(title: context.t('جرّب البحث عن', 'Try searching for')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final SearchPreset s in searchPresets(context))
                    UiChip(label: s.label, icon: s.icon, selected: false, onTap: () => _preset(s)),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------- results --

  String _scopeLabel(BuildContext context, SearchScope s) => switch (s) {
    SearchScope.all => context.t('الكل', 'All'),
    SearchScope.players => context.t('لاعبون', 'Players'),
    SearchScope.teams => context.t('فرق', 'Teams'),
    SearchScope.venues => context.t('ملاعب', 'Pitches'),
    SearchScope.posts => context.t('منشورات', 'Posts'),
    SearchScope.tournaments => context.t('بطولات', 'Tournaments'),
  };

  int _scopeCount(SearchResults r, SearchScope s) => switch (s) {
    SearchScope.all => r.total,
    SearchScope.players => r.players.length,
    SearchScope.teams => r.teams.length,
    SearchScope.venues => r.venues.length,
    SearchScope.posts => r.posts.length + r.tags.length,
    SearchScope.tournaments => r.tournaments.length,
  };

  Widget _section<T>(
    BuildContext context, {
    required SearchScope scope,
    required String title,
    required List<T> items,
    required Widget Function(T item) tile,
  }) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }
    final bool all = _scope == SearchScope.all;
    final List<T> shown = all ? items.take(_preview).toList() : items;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (all)
          UiSectionHeader(
            title: title,
            action: items.length > _preview ? context.t('عرض الكل', 'See all') : null,
            onAction: items.length > _preview ? () => setState(() => _scope = scope) : null,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          ),
        for (final T item in shown) tile(item),
      ],
    );
  }

  Widget _results(BuildContext context, AppState app) {
    return Watch(
      on: <Listenable>[app.search, app.social, app.teams, app.tournaments, app.directory, app.auth],
      builder: (BuildContext context) {
        if (_query.isEmpty && !_filters.active) {
          return _searchHome(context, app);
        }
        final SearchResults? r = _found;
        if (r == null) {
          return _failure == null
              ? const ListSkeleton(rows: 7)
              : FailureView(failure: _failure!, retry: _ask);
        }
        final bool scoped = _scope != SearchScope.all;
        final bool empty = scoped ? _scopeCount(r, _scope) == 0 : r.isEmpty;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: UiTabs(
                scrollable: true,
                index: SearchScope.values.indexOf(_scope),
                onChanged: (int i) => setState(() => _scope = SearchScope.values[i]),
                tabs: <UiTabItem>[
                  for (final SearchScope s in SearchScope.values)
                    UiTabItem(
                      label: _scopeLabel(context, s),
                      count: _scopeCount(r, s) == 0 ? null : _scopeCount(r, s),
                    ),
                ],
              ),
            ),
            SizedBox(height: 4, child: _asking ? const LinearProgressIndicator(minHeight: 2) : null),
            Expanded(
              child: empty
                  ? (_asking ? const ListSkeleton(rows: 7) : _noResults(context))
                  : ListView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.only(bottom: 28),
                      children: <Widget>[
                        if (_scope == SearchScope.all || _scope == SearchScope.posts)
                          _section<TrendingTag>(
                            context,
                            scope: SearchScope.posts,
                            title: context.t('وسوم', 'Hashtags'),
                            items: r.tags,
                            tile: (TrendingTag t) => TagTile(tag: t, onOpen: _remember),
                          ),
                        if (_scope == SearchScope.all || _scope == SearchScope.players)
                          _section<UserProfile>(
                            context,
                            scope: SearchScope.players,
                            title: context.t('لاعبون', 'Players'),
                            items: r.players,
                            tile: (UserProfile u) => PlayerTile(user: u, onOpen: _remember),
                          ),
                        if (_scope == SearchScope.all || _scope == SearchScope.teams)
                          _section<Team>(
                            context,
                            scope: SearchScope.teams,
                            title: context.t('فرق', 'Teams'),
                            items: r.teams,
                            tile: (Team t) => TeamTile(team: t, onOpen: _remember),
                          ),
                        if (_scope == SearchScope.all || _scope == SearchScope.venues)
                          _section<Venue>(
                            context,
                            scope: SearchScope.venues,
                            title: context.t('ملاعب', 'Pitches'),
                            items: r.venues,
                            tile: (Venue v) => VenueTile(venue: v, onOpen: _remember),
                          ),
                        if (_scope == SearchScope.all || _scope == SearchScope.tournaments)
                          _section<Tournament>(
                            context,
                            scope: SearchScope.tournaments,
                            title: context.t('بطولات', 'Tournaments'),
                            items: r.tournaments,
                            tile: (Tournament t) => TournamentTile(tournament: t, onOpen: _remember),
                          ),
                        if (_scope == SearchScope.all || _scope == SearchScope.posts)
                          _section<Post>(
                            context,
                            scope: SearchScope.posts,
                            title: context.t('منشورات', 'Posts'),
                            items: r.posts,
                            tile: (Post p) => PostTile(post: p, onOpen: _remember),
                          ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _noResults(BuildContext context) {
    final String q = _query;
    return UiEmpty(
      icon: Icons.search_off_rounded,
      title: q.isEmpty
          ? context.t('لا نتائج مطابقة', 'Nothing matches')
          : context.t('لا نتائج لـ «$q»', 'No results for “$q”'),
      description: context.t(
        'تأكد من الكتابة أو جرّب كلمات أقل أو أخف التصفية.',
        'Check the spelling, try fewer words or loosen the filters.',
      ),
      action: _filters.active || _scope != SearchScope.all
          ? UiButton(
              label: context.t('مسح التصفية', 'Clear filters'),
              variant: UiButtonVariant.outline,
              onPressed: () {
                setState(() => _scope = SearchScope.all);
                _filterBy(const SearchFilters());
              },
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Scaffold(
      backgroundColor: context.ui.background,
      body: SafeArea(
        bottom: false,
        child: UiMaxWidth(
          maxWidth: 720,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _header(context),
              _activeFilters(context),
              Expanded(child: _searching ? _results(context, app) : ExploreBrowse(onPreset: _preset)),
            ],
          ),
        ),
      ),
    );
  }
}
