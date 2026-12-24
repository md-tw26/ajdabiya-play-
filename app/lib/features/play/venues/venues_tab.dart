import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/logic/play_rules.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/play/venues/venue_card.dart';
import 'package:ajdabiya_play/features/play/venues/venue_filters_sheet.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/booking_controller.dart' show BookingController;

/// Pitches to book: search by name or neighbourhood, narrow by size, floor
/// and price, and sort.
class VenuesTab extends StatefulWidget {
  const VenuesTab({super.key});

  @override
  State<VenuesTab> createState() => _VenuesTabState();
}

class _VenuesTabState extends State<VenuesTab> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  VenueFilter _filter = const VenueFilter();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final BookingController booking = context.app.booking;
    await Future.wait(<Future<void>>[booking.loadVenues(), booking.loadHours()]);
  }

  Future<void> _openFilters() async {
    final VenueFilter? next = await showVenueFiltersSheet(context, _filter);
    if (next != null && mounted) {
      setState(() => _filter = next);
    }
  }

  void _clearAll() {
    _search.clear();
    setState(() {
      _query = '';
      _filter = const VenueFilter();
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    return Watch(
      on: <Listenable>[app.booking, app.directory],
      builder: (BuildContext context) {
        final List<Venue> venues = filterVenues(
          app.directory.venues,
          _filter,
          query: _query,
          isFavorite: (Venue v) => v.favorite,
          ratingOf: (Venue v) => v.rating,
        );
        final bool narrowed = _filter.active || _query.trim().isNotEmpty;
        return LoadGate(
          load: app.booking.venuesLoad,
          retry: _reload,
          skeleton: const CardListSkeleton(),
          builder: (BuildContext context) => RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: UiSearchField(
                        controller: _search,
                        hint: context.t('ابحث باسم الملعب أو الحي', 'Search by pitch or neighbourhood'),
                        onChanged: (String v) => setState(() => _query = v),
                        onClear: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    UiIconButton(
                      icon: Icons.tune_rounded,
                      tooltip: context.t('تصفية وترتيب', 'Filter and sort'),
                      showDot: _filter.active || _filter.sort != VenueSort.recommended,
                      iconColor: _filter.active ? p.primaryInk : null,
                      onPressed: _openFilters,
                    ),
                  ],
                ),
                if (_filter.active || _filter.sort != VenueSort.recommended) ...<Widget>[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      if (_filter.sort != VenueSort.recommended)
                        UiChip(
                          label: venueSortLabel(context, _filter.sort),
                          icon: Icons.close_rounded,
                          selected: true,
                          onTap: () =>
                              setState(() => _filter = _filter.copyWith(sort: VenueSort.recommended)),
                        ),
                      if (_filter.type != null)
                        UiChip(
                          label: _filter.type!.code,
                          icon: Icons.close_rounded,
                          selected: true,
                          onTap: () => setState(() => _filter = _filter.copyWith(clearType: true)),
                        ),
                      if (_filter.surface != null)
                        UiChip(
                          label: context.bi(_filter.surface!.label),
                          icon: Icons.close_rounded,
                          selected: true,
                          onTap: () => setState(() => _filter = _filter.copyWith(clearSurface: true)),
                        ),
                      if (_filter.maxPrice != null)
                        UiChip(
                          label: context.t(
                            'حتى ${context.fmtMoney(_filter.maxPrice!)}',
                            'Up to ${context.fmtMoney(_filter.maxPrice!)}',
                          ),
                          icon: Icons.close_rounded,
                          selected: true,
                          onTap: () => setState(() => _filter = _filter.copyWith(clearMaxPrice: true)),
                        ),
                      if (_filter.favoritesOnly)
                        UiChip(
                          label: context.t('المفضلة', 'Favourites'),
                          icon: Icons.close_rounded,
                          selected: true,
                          onTap: () => setState(() => _filter = _filter.copyWith(favoritesOnly: false)),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                if (venues.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 24),
                    child: UiEmpty(
                      icon: Icons.stadium_outlined,
                      title: narrowed
                          ? context.t('لا ملاعب بهذه المواصفات', 'No pitches match')
                          : context.t('لا توجد ملاعب بعد', 'No pitches yet'),
                      description: narrowed
                          ? context.t(
                              'جرّب تخفيف التصفية أو بحثاً آخر.',
                              'Try fewer filters or another search.',
                            )
                          : context.t(
                              'سنضيف ملاعب مدينتك قريباً.',
                              'We are adding your city\'s pitches soon.',
                            ),
                      action: narrowed
                          ? UiButton(
                              label: context.t('إعادة ضبط', 'Reset'),
                              variant: UiButtonVariant.outline,
                              onPressed: _clearAll,
                            )
                          : null,
                    ),
                  )
                else ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      context.countOf(
                        venues.length,
                        ar: ('ملعب', 'ملعبان', 'ملاعب', 'ملعباً'),
                        en: ('pitch', 'pitches'),
                      ),
                      style: context.tMutedSm,
                    ),
                  ),
                  for (final Venue v in venues)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: VenueCard(venue: v),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
