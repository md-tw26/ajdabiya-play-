import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/input_formatters.dart';
import 'package:ajdabiya_play/data/geo.dart';
import 'package:ajdabiya_play/data/logic/map_link.dart';
import 'package:ajdabiya_play/data/models/media_file.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/play/play_labels.dart' show facilityIcon;
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/pick_media.dart';
import 'package:ajdabiya_play/shared/widgets/home_place_fields.dart';
import 'package:ajdabiya_play/shared/widgets/remote_image.dart';
import 'package:ajdabiya_play/state/app_core.dart' show OutgoingFile;
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:ajdabiya_play/state/pitch_manager.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter, TextInputFormatter;

/// Add a pitch, or change one: photos, name, place, size, price, hours and
/// what it offers.
class PitchFormScreen extends StatefulWidget {
  const PitchFormScreen({super.key, this.venue});

  /// Null to add a pitch.
  final Venue? venue;

  @override
  State<PitchFormScreen> createState() => _PitchFormScreenState();
}

class _PitchFormScreenState extends State<PitchFormScreen> {
  static const int _mostPhotos = 8;

  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final Venue? _was = widget.venue;
  late final TextEditingController _nameAr = TextEditingController(text: _was?.name.ar);
  late final TextEditingController _nameEn = TextEditingController(text: _was?.name.en);
  late final TextEditingController _price = TextEditingController(
    text: _was == null ? '' : '${_was.pricePerHour}',
  );
  late final TextEditingController _phone = TextEditingController(text: _was?.phone);
  late final TextEditingController _about = TextEditingController(text: _was?.about.ar);
  late final TextEditingController _map = TextEditingController(
    text: _was != null && _was.onMap ? '${_was.latitude}, ${_was.longitude}' : '',
  );
  late VenueType _type = _was?.type ?? VenueType.five;
  late PitchSurface _surface = _was?.surface ?? PitchSurface.artificial;
  late final Set<Facility> _facilities = <Facility>{...?_was?.facilities};
  late int _open = _was?.openHour ?? 16;
  late int _close = _was?.closeHour ?? 24;
  late final List<MediaFile> _kept = <MediaFile>[...?_was?.photos];
  final List<OutgoingFile> _added = <OutgoingFile>[];
  (City, Place?)? _place;
  bool _busy = false;

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _nameAr,
      _nameEn,
      _price,
      _phone,
      _about,
      _map,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  City? get _city =>
      _place?.$1 ??
      context.app.directory.cities
          .where((City c) => _was == null ? c.id == context.app.auth.me.cityId : c.id == _was.cityId)
          .firstOrNull ??
      (_was == null ? context.app.directory.cities.firstOrNull : null);

  Place? get _district =>
      _place != null ? _place!.$2 : _city?.districts.where((Place d) => d.id == _was?.districtId).firstOrNull;

  Future<void> _addPhotos() async {
    final List<OutgoingFile> files = await pickPhotos(
      context,
      most: _mostPhotos - _kept.length - _added.length,
    );
    if (files.isNotEmpty && mounted) {
      setState(() => _added.addAll(files));
    }
  }

  String? _mapProblem(String? text) {
    final String t = (text ?? '').trim();
    return t.isEmpty || mapPoint(t) != null
        ? null
        : context.t(
            'لم نجد إحداثيات. الصقها هكذا: 30.7554, 20.2263',
            'No coordinates found. Paste them like: 30.7554, 20.2263',
          );
  }

  Future<void> _save() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) {
      return;
    }
    final City? city = _city;
    if (city == null) {
      UiToast.error(context.t('اختر المدينة', 'Choose the city'));
      return;
    }
    FocusScope.of(context).unfocus();
    final (double, double)? point = mapPoint(_map.text);
    setState(() => _busy = true);
    final Outcome<void> r = await context.app.pitches.save(
      PitchForm(
        nameAr: _nameAr.text,
        nameEn: _nameEn.text,
        cityId: city.id,
        districtId: _district?.id,
        type: _type,
        surface: _surface,
        price: int.tryParse(_price.text) ?? 0,
        facilities: Facility.values.where(_facilities.contains).toList(),
        openHour: _open,
        closeHour: _close,
        phone: _phone.text,
        about: _about.text,
        latitude: point?.$1,
        longitude: point?.$2,
        keepPhotos: <String>[for (final MediaFile f in _kept) f.id],
        newPhotos: _added,
      ),
      pitchId: _was?.id,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (showFailure(context, r)) {
      return;
    }
    Navigator.of(context).pop();
    if (_was == null) {
      UiToast.success(
        context.t('وصلنا ملعبك', 'We got your pitch'),
        description: context.t(
          'نراجعه ثم يظهر للاعبين. يصلك إشعار.',
          'We review it, then players can see it. We will notify you.',
        ),
      );
    } else {
      UiToast.success(context.t('حُفظت التغييرات', 'Changes saved'));
    }
  }

  // ------------------------------------------------------------------ parts --

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Text(text, style: context.tLabel),
  );

  Widget _photo(Widget picture, VoidCallback onRemove) => SizedBox(
    width: 96,
    height: 96,
    child: Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ClipRRect(borderRadius: UiRadius.rLg, child: picture),
        PositionedDirectional(
          top: 4,
          end: 4,
          child: UiPressable(
            onTap: onRemove,
            semanticLabel: context.t('إزالة الصورة', 'Remove the photo'),
            builder: (BuildContext context, Set<WidgetState> s) => Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(color: Color(0xB3000000), shape: BoxShape.circle),
              child: const Icon(Icons.close_rounded, size: 16, color: Color(0xFFFFFFFF)),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _photos(BuildContext context) {
    final UiPalette p = context.ui;
    final int count = _kept.length + _added.length;
    return SizedBox(
      height: 96,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: <Widget>[
          if (count < _mostPhotos)
            UiPressable(
              onTap: _addPhotos,
              semanticLabel: context.t('أضف صوراً', 'Add photos'),
              builder: (BuildContext context, Set<WidgetState> s) => Container(
                width: 96,
                decoration: BoxDecoration(
                  color: s.contains(WidgetState.hovered) ? p.accent : p.subtle,
                  borderRadius: UiRadius.rLg,
                  border: Border.all(color: p.border),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(Icons.add_photo_alternate_outlined, color: p.primaryInk),
                    const SizedBox(height: 4),
                    Text(ltr('$count/$_mostPhotos'), style: context.tMutedSm),
                  ],
                ),
              ),
            ),
          for (final MediaFile f in _kept) ...<Widget>[
            const SizedBox(width: 8),
            _photo(RemoteImage(f.thumb), () => setState(() => _kept.remove(f))),
          ],
          for (final OutgoingFile f in _added) ...<Widget>[
            const SizedBox(width: 8),
            _photo(Image.memory(f.bytes, fit: BoxFit.cover), () => setState(() => _added.remove(f))),
          ],
        ],
      ),
    );
  }

  UiSelect<int> _hour(
    BuildContext context,
    String label,
    int value,
    List<int> hours,
    ValueChanged<int> set,
  ) => UiSelect<int>(
    label: label,
    value: value,
    sheetTitle: label,
    options: <UiSelectOption<int>>[
      for (final int h in hours)
        UiSelectOption<int>(
          value: h,
          label: context.fmtClock(DateTime(2000, 1, 1, h)),
          subtitle: h >= 24 ? context.t('بعد منتصف الليل', 'After midnight') : null,
        ),
    ],
    onChanged: set,
  );

  @override
  Widget build(BuildContext context) {
    final bool adding = _was == null;
    return Scaffold(
      appBar: UiAppBar(
        title: adding ? context.t('ملعب جديد', 'New pitch') : context.t('تعديل الملعب', 'Edit pitch'),
      ),
      body: UiMaxWidth(
        maxWidth: 560,
        child: Form(
          key: _form,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: <Widget>[
              Text(context.t('الصور', 'Photos'), style: context.tLabel),
              const SizedBox(height: 10),
              _photos(context),
              const SizedBox(height: 20),
              UiTextFormField(
                controller: _nameAr,
                label: context.t('اسم الملعب', 'Pitch name'),
                hint: context.t('مثال: ملعب الواحة', 'e.g. Al-Waha pitch'),
                maxLength: 60,
                required: true,
                validator: (String? v) => (v ?? '').trim().length < 3
                    ? context.t('ثلاثة أحرف على الأقل', 'At least three letters')
                    : null,
              ),
              const SizedBox(height: 14),
              UiTextFormField(
                controller: _nameEn,
                label: context.t('الاسم بالإنجليزية (اختياري)', 'Name in English (optional)'),
                textDirection: TextDirection.ltr,
                maxLength: 60,
              ),
              const SizedBox(height: 14),
              HomePlaceFields(
                city: _city,
                district: _district,
                onChanged: (City c, Place? d) => setState(() => _place = (c, d)),
              ),
              const SizedBox(height: 14),
              UiTextFormField(
                controller: _map,
                label: context.t('الموقع على الخريطة (اختياري)', 'Place on the map (optional)'),
                description: context.t(
                  'في خرائط جوجل اضغط مطولاً على الملعب، ثم انسخ الرقمين والصقهما هنا.',
                  'In Google Maps press and hold on the pitch, then copy the two numbers and paste them here.',
                ),
                hint: '30.7554, 20.2263',
                leading: const Icon(Icons.place_outlined),
                textDirection: TextDirection.ltr,
                validator: _mapProblem,
              ),
              _label(context.t('الحجم', 'Size')),
              UiChipRow<VenueType>(
                values: VenueType.values,
                selected: _type,
                labelOf: (VenueType t) => t.code,
                onSelected: (VenueType t) => setState(() => _type = t),
                padding: EdgeInsets.zero,
              ),
              _label(context.t('الأرضية', 'Surface')),
              UiChipRow<PitchSurface>(
                values: PitchSurface.values,
                selected: _surface,
                labelOf: (PitchSurface s) => context.bi(s.label),
                onSelected: (PitchSurface s) => setState(() => _surface = s),
                padding: EdgeInsets.zero,
              ),
              const SizedBox(height: 20),
              UiTextFormField(
                controller: _price,
                label: context.t('سعر الساعة (د.ل)', 'Price per hour (LYD)'),
                leading: const Icon(Icons.payments_outlined),
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                maxLength: 4,
                required: true,
                inputFormatters: <TextInputFormatter>[
                  const WesternDigitsFormatter(),
                  FilteringTextInputFormatter.digitsOnly,
                ],
                validator: (String? v) {
                  final int n = int.tryParse(v ?? '') ?? 0;
                  return n >= 1 && n <= 5000 ? null : context.t('من 1 إلى 5000', 'Between 1 and 5000');
                },
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _hour(
                      context,
                      context.t('يفتح', 'Opens'),
                      _open,
                      <int>[for (int h = 5; h <= 22; h++) h],
                      (int h) => setState(() {
                        _open = h;
                        if (_close <= h) {
                          _close = h + 1;
                        }
                      }),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _hour(context, context.t('يغلق', 'Closes'), _close, <int>[
                      for (int h = _open + 1; h <= 28; h++) h,
                    ], (int h) => setState(() => _close = h)),
                  ),
                ],
              ),
              _label(context.t('المرافق', 'Facilities')),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final Facility f in Facility.values)
                    UiChip(
                      label: context.bi(f.label),
                      icon: facilityIcon(f),
                      selected: _facilities.contains(f),
                      onTap: () => setState(() {
                        if (!_facilities.remove(f)) {
                          _facilities.add(f);
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              UiTextFormField(
                controller: _phone,
                label: context.t('هاتف الملعب', 'Pitch phone'),
                leading: const Icon(Icons.call_outlined),
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                maxLength: 20,
                inputFormatters: const <TextInputFormatter>[WesternDigitsFormatter()],
              ),
              const SizedBox(height: 14),
              UiTextFormField(
                controller: _about,
                label: context.t('عن الملعب', 'About the pitch'),
                hint: context.t(
                  'ما الذي يميّزه؟ وكيف يصل اللاعبون؟',
                  'What is special about it? How to get there?',
                ),
                minLines: 3,
                maxLines: 6,
                maxLength: 600,
                showCounter: true,
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: UiStickyBar(
        child: UiButton(
          label: adding
              ? context.t('أرسل للمراجعة', 'Send for review')
              : context.t('حفظ التغييرات', 'Save changes'),
          variant: UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _save,
        ),
      ),
    );
  }
}
