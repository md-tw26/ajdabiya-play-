import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/logic/play_rules.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/explore/search_filters_sheet.dart' show kPriceCeilings;

String venueSortLabel(BuildContext context, VenueSort s) => switch (s) {
  VenueSort.recommended => context.t('الموصى بها', 'Recommended'),
  VenueSort.nearest => context.t('الأقرب', 'Nearest'),
  VenueSort.cheapest => context.t('الأرخص', 'Cheapest'),
  VenueSort.topRated => context.t('الأعلى تقييماً', 'Top rated'),
};

/// Size, surface, price and the order of the pitch list. Completes with the
/// new filter, or null when dismissed.
Future<VenueFilter?> showVenueFiltersSheet(BuildContext context, VenueFilter current) {
  return showUiSheet<VenueFilter>(
    context,
    title: context.t('تصفية الملاعب', 'Filter pitches'),
    builder: (BuildContext ctx) => _Body(initial: current),
  );
}

class _Body extends StatefulWidget {
  const _Body({required this.initial});

  final VenueFilter initial;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  late VenueFilter _f = widget.initial;

  Widget _group(String title, Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: context.tLabel),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _group(
          context.t('الترتيب', 'Sort by'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final VenueSort s in VenueSort.values)
                UiChip(
                  label: venueSortLabel(context, s),
                  selected: _f.sort == s,
                  onTap: () => setState(() => _f = _f.copyWith(sort: s)),
                ),
            ],
          ),
        ),
        _group(
          context.t('حجم الملعب', 'Pitch size'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              UiChip(
                label: context.t('الكل', 'Any'),
                selected: _f.type == null,
                onTap: () => setState(() => _f = _f.copyWith(clearType: true)),
              ),
              for (final VenueType t in VenueType.values)
                UiChip(
                  label: t.code,
                  selected: _f.type == t,
                  onTap: () => setState(() => _f = _f.copyWith(type: t)),
                ),
            ],
          ),
        ),
        _group(
          context.t('الأرضية', 'Surface'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              UiChip(
                label: context.t('الكل', 'Any'),
                selected: _f.surface == null,
                onTap: () => setState(() => _f = _f.copyWith(clearSurface: true)),
              ),
              for (final PitchSurface s in PitchSurface.values)
                UiChip(
                  label: context.bi(s.label),
                  selected: _f.surface == s,
                  onTap: () => setState(() => _f = _f.copyWith(surface: s)),
                ),
            ],
          ),
        ),
        _group(
          context.t('أقصى سعر للساعة', 'Max price per hour'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              UiChip(
                label: context.t('أي سعر', 'Any price'),
                selected: _f.maxPrice == null,
                onTap: () => setState(() => _f = _f.copyWith(clearMaxPrice: true)),
              ),
              for (final int v in kPriceCeilings)
                UiChip(
                  label: context.t('حتى ${context.fmtMoney(v)}', 'Up to ${context.fmtMoney(v)}'),
                  selected: _f.maxPrice == v,
                  onTap: () => setState(() => _f = _f.copyWith(maxPrice: v)),
                ),
            ],
          ),
        ),
        UiSwitchTile(
          title: context.t('المفضلة فقط', 'Favourites only'),
          icon: Icons.favorite_border_rounded,
          value: _f.favoritesOnly,
          onChanged: (bool v) => setState(() => _f = _f.copyWith(favoritesOnly: v)),
        ),
        const SizedBox(height: 20),
        Row(
          children: <Widget>[
            Expanded(
              child: UiButton(
                label: context.t('إعادة ضبط', 'Reset'),
                variant: UiButtonVariant.outline,
                size: UiButtonSize.lg,
                onPressed: () => Navigator.of(context).pop(const VenueFilter()),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: UiButton(
                label: context.t('تطبيق', 'Apply'),
                size: UiButtonSize.lg,
                onPressed: () => Navigator.of(context).pop(_f),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
