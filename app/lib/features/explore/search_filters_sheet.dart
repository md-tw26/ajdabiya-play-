import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/state/search_service.dart';

/// The price ceilings offered for pitches, in dinars per hour.
const List<int> kPriceCeilings = <int>[100, 150, 200, 300];

/// Narrow a search by position, "looking for a team", pitch size or price.
/// Completes with the new filters, or null if the sheet was dismissed.
Future<SearchFilters?> showSearchFiltersSheet(BuildContext context, SearchFilters current) {
  return showUiSheet<SearchFilters>(
    context,
    title: context.t('تصفية النتائج', 'Filter results'),
    builder: (BuildContext ctx) => _FiltersBody(initial: current),
  );
}

class _FiltersBody extends StatefulWidget {
  const _FiltersBody({required this.initial});

  final SearchFilters initial;

  @override
  State<_FiltersBody> createState() => _FiltersBodyState();
}

class _FiltersBodyState extends State<_FiltersBody> {
  late PlayPosition? _position = widget.initial.position;
  late bool _looking = widget.initial.lookingForTeam;
  late VenueType? _type = widget.initial.venueType;
  late int? _price = widget.initial.maxPrice;

  SearchFilters get _value =>
      SearchFilters(position: _position, lookingForTeam: _looking, venueType: _type, maxPrice: _price);

  Widget _group(BuildContext context, String title, Widget child) {
    return Padding(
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
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _group(
          context,
          context.t('لاعبون: المركز', 'Players: position'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              UiChip(
                label: context.t('الكل', 'Any'),
                selected: _position == null,
                onTap: () => setState(() => _position = null),
              ),
              for (final PlayPosition p in PlayPosition.values)
                UiChip(
                  label: context.bi(p.label),
                  selected: _position == p,
                  onTap: () => setState(() => _position = p),
                ),
            ],
          ),
        ),
        UiSwitchTile(
          title: context.t('يبحث عن فريق', 'Looking for a team'),
          subtitle: context.t(
            'يظهر اللاعبون الذين فعّلوا هذا الخيار فقط.',
            'Only players who turned this on.',
          ),
          icon: Icons.person_search_outlined,
          value: _looking,
          onChanged: (bool v) => setState(() => _looking = v),
        ),
        const SizedBox(height: 20),
        _group(
          context,
          context.t('ملاعب: الحجم', 'Pitches: size'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              UiChip(
                label: context.t('الكل', 'Any'),
                selected: _type == null,
                onTap: () => setState(() => _type = null),
              ),
              for (final VenueType t in VenueType.values)
                UiChip(label: t.code, selected: _type == t, onTap: () => setState(() => _type = t)),
            ],
          ),
        ),
        _group(
          context,
          context.t('ملاعب: أقصى سعر للساعة', 'Pitches: max price per hour'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              UiChip(
                label: context.t('أي سعر', 'Any price'),
                selected: _price == null,
                onTap: () => setState(() => _price = null),
              ),
              for (final int v in kPriceCeilings)
                UiChip(
                  label: context.t('حتى ${context.fmtMoney(v)}', 'Up to ${context.fmtMoney(v)}'),
                  selected: _price == v,
                  onTap: () => setState(() => _price = v),
                ),
            ],
          ),
        ),
        Row(
          children: <Widget>[
            Expanded(
              child: UiButton(
                label: context.t('إعادة ضبط', 'Reset'),
                variant: UiButtonVariant.outline,
                size: UiButtonSize.lg,
                onPressed: () => Navigator.of(context).pop(const SearchFilters()),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: UiButton(
                label: context.t('تطبيق', 'Apply'),
                variant: UiButtonVariant.gradient,
                size: UiButtonSize.lg,
                onPressed: () => Navigator.of(context).pop(_value),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
