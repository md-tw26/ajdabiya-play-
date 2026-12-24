import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/geo.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';

/// Two selects, city and district, from the list the server keeps.
class HomePlaceFields extends StatelessWidget {
  const HomePlaceFields({super.key, required this.city, required this.district, required this.onChanged});

  final City? city;
  final Place? district;
  final void Function(City city, Place? district) onChanged;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return LoadOnce(
      load: app.auth.loadSetup,
      child: Watch(
        on: <Listenable>[app.auth],
        builder: (BuildContext context) {
          final List<City> cities = app.directory.cities;
          final List<Place> districts = city?.districts ?? const <Place>[];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              UiSelect<City>(
                label: context.t('المدينة', 'City'),
                hint: context.t('اختر المدينة', 'Choose your city'),
                leadingIcon: Icons.location_city_rounded,
                sheetTitle: context.t('اختر المدينة', 'Choose your city'),
                value: city,
                enabled: cities.isNotEmpty,
                options: <UiSelectOption<City>>[
                  for (final City c in cities) UiSelectOption<City>(value: c, label: context.bi(c.name)),
                ],
                onChanged: (City c) => onChanged(c, c.districts.firstOrNull),
              ),
              const SizedBox(height: 14),
              UiSelect<Place>(
                label: context.t('الحي', 'District'),
                hint: context.t('اختر الحي', 'Choose your district'),
                leadingIcon: Icons.place_outlined,
                sheetTitle: context.t('اختر الحي', 'Choose your district'),
                value: district,
                enabled: districts.isNotEmpty,
                options: <UiSelectOption<Place>>[
                  for (final Place d in districts) UiSelectOption<Place>(value: d, label: context.bi(d.name)),
                ],
                onChanged: (Place d) => onChanged(city!, d),
              ),
            ],
          );
        },
      ),
    );
  }
}
