import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/validators.dart';
import 'package:ajdabiya_play/data/geo.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/pick_media.dart';
import 'package:ajdabiya_play/shared/widgets/home_place_fields.dart';
import 'package:ajdabiya_play/shared/widgets/position_picker.dart';
import 'package:ajdabiya_play/shared/widgets/username_field.dart';
import 'package:ajdabiya_play/state/app_core.dart' show OutgoingFile;
import 'package:ajdabiya_play/state/outcome.dart';

/// Change anything about your profile: names, username, bio, how you play,
/// where you live. Leaving with unsaved changes asks first.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final GlobalKey<UsernameFieldState> _usernameKey = GlobalKey<UsernameFieldState>();
  late final UserProfile _start = context.app.auth.me;
  late final TextEditingController _name = TextEditingController(text: _start.name);
  late final TextEditingController _nameEn = TextEditingController(text: _start.nameEn);
  late final TextEditingController _username = TextEditingController(text: _start.username);
  late final TextEditingController _bio = TextEditingController(text: _start.bio);

  late PlayPosition _position = _start.position;
  late PreferredFoot _foot = _start.foot;
  late PlayerLevel _level = _start.level;
  late int _number = _start.number;
  late bool _looking = _start.lookingForTeam;

  /// Null until a different place is chosen.
  (City, Place?)? _moved;

  bool _busy = false;
  bool _saved = false;
  bool _photoBusy = false;

  @override
  void initState() {
    super.initState();
    for (final TextEditingController c in <TextEditingController>[_name, _nameEn, _username, _bio]) {
      c.addListener(_changed);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _nameEn.dispose();
    _username.dispose();
    _bio.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  bool get _dirty =>
      _name.text.trim() != _start.name ||
      _nameEn.text.trim() != _start.nameEn ||
      _username.text.trim() != _start.username ||
      _bio.text.trim() != _start.bio ||
      _position != _start.position ||
      _foot != _start.foot ||
      _level != _start.level ||
      _number != _start.number ||
      _looking != _start.lookingForTeam ||
      _city?.id != (_start.cityId.isEmpty ? null : _start.cityId) && _city != null ||
      _moved != null && _district?.id != _start.districtId;

  City? get _city {
    if (_moved case (final City city, _)) {
      return city;
    }
    return context.app.directory.cities.where((City c) => c.id == _start.cityId).firstOrNull;
  }

  Place? get _district => _moved != null
      ? _moved!.$2
      : _city?.districts.where((Place d) => d.id == _start.districtId).firstOrNull;

  Future<void> _photo() async {
    final OutgoingFile? photo = await pickPhoto(context);
    if (photo != null && mounted) {
      await _sendPhoto(photo);
    }
  }

  /// The photo is saved at once: it does not wait for the other fields.
  Future<void> _sendPhoto(OutgoingFile? photo) async {
    setState(() => _photoBusy = true);
    final String done = photo == null
        ? context.t('أُزيلت الصورة', 'Photo removed')
        : context.t('تغيّرت صورتك', 'Photo changed');
    final Outcome<void> r = await context.app.auth.changePhoto(photo);
    if (!mounted) {
      return;
    }
    setState(() => _photoBusy = false);
    if (!showFailure(context, r)) {
      UiToast.success(done);
    }
  }

  Future<void> _save() async {
    if (_busy) {
      return;
    }
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) {
      return;
    }
    setState(() => _busy = true);
    final Outcome<void> r = await context.app.auth.saveProfile(
      name: _name.text,
      nameEn: _nameEn.text,
      username: _username.text,
      bio: _bio.text,
      cityId: _moved == null ? null : _city?.id,
      districtId: _moved == null ? null : _district?.id,
      position: _position,
      foot: _foot,
      level: _level,
      number: _number,
      lookingForTeam: _looking,
    );
    if (!mounted) {
      return;
    }
    if (!r.ok) {
      setState(() => _busy = false);
      if (r.failure!.code == 'username_taken') {
        _usernameKey.currentState?.markTaken();
        _form.currentState!.validate();
      } else {
        showFailure(context, r);
      }
      return;
    }
    UiToast.success(context.t('تم حفظ ملفك', 'Profile saved'));
    setState(() => _saved = true);
    Navigator.of(context).pop();
  }

  Future<void> _confirmLeave() async {
    final String title = context.t('تجاهل التغييرات؟', 'Discard your changes?');
    final String detail = context.t('لم تحفظ تعديلاتك بعد.', 'You have not saved your edits yet.');
    final String yes = context.t('تجاهل', 'Discard');
    final String no = context.t('متابعة التعديل', 'Keep editing');
    final bool discard = await showUiConfirm(
      context,
      title: title,
      description: detail,
      confirmLabel: yes,
      cancelLabel: no,
      destructive: true,
    );
    if (discard && mounted) {
      setState(() => _saved = true);
      Navigator.of(context).pop();
    }
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: context.tLabel),
  );

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final bool dirty = _dirty;
    return PopScope(
      canPop: !dirty || _saved,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) {
          _confirmLeave();
        }
      },
      child: Scaffold(
        appBar: UiAppBar(title: context.t('تعديل الملف الشخصي', 'Edit profile')),
        body: UiMaxWidth(
          maxWidth: 560,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _PhotoRow(
                  name: _name.text.isEmpty ? _start.name : _name.text,
                  busy: _photoBusy,
                  onChange: _photo,
                  onRemove: () => _sendPhoto(null),
                ),
                const SizedBox(height: 24),
                Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      UiTextFormField(
                        controller: _name,
                        label: context.t('الاسم', 'Name'),
                        leading: const Icon(Icons.person_outline_rounded),
                        textInputAction: TextInputAction.next,
                        capitalization: TextCapitalization.words,
                        maxLength: 40,
                        required: true,
                        validator: (String? v) {
                          final FieldError? e = validateName(v);
                          return e == null ? null : context.fieldMessage(e);
                        },
                      ),
                      const SizedBox(height: 16),
                      UiTextFormField(
                        controller: _nameEn,
                        label: context.t('الاسم بالإنجليزية', 'Name in English'),
                        description: context.t(
                          'اختياري: يظهر لمن يستخدم التطبيق بالإنجليزية.',
                          'Optional: shown to people using the app in English.',
                        ),
                        leading: const Icon(Icons.badge_outlined),
                        textDirection: TextDirection.ltr,
                        textInputAction: TextInputAction.next,
                        capitalization: TextCapitalization.words,
                        maxLength: 40,
                      ),
                      const SizedBox(height: 16),
                      UsernameField(key: _usernameKey, controller: _username, initial: _start.username),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                UiTextField(
                  controller: _bio,
                  label: context.t('نبذة عنك', 'About you'),
                  hint: context.t(
                    'مثال: مهاجم أحب اللعب الخماسي مساءً',
                    'e.g. Striker who loves evening five-a-side',
                  ),
                  maxLines: 4,
                  minLines: 3,
                  maxLength: 160,
                  showCounter: true,
                ),
                UiSectionHeader(
                  title: context.t('كيف تلعب', 'How you play'),
                  padding: const EdgeInsets.fromLTRB(0, 28, 0, 12),
                ),
                _label(context.t('مركزك المفضل', 'Your position')),
                PositionPicker(
                  value: _position,
                  onChanged: (PlayPosition v) => setState(() => _position = v),
                ),
                const SizedBox(height: 20),
                _label(context.t('القدم المفضلة', 'Preferred foot')),
                UiChipRow<PreferredFoot>(
                  values: PreferredFoot.values,
                  labelOf: (PreferredFoot f) => context.bi(f.label),
                  selected: _foot,
                  onSelected: (PreferredFoot f) => setState(() => _foot = f),
                  padding: EdgeInsets.zero,
                ),
                const SizedBox(height: 20),
                _label(context.t('مستواك', 'Your level')),
                UiChipRow<PlayerLevel>(
                  values: PlayerLevel.values,
                  labelOf: (PlayerLevel l) => context.bi(l.label),
                  selected: _level,
                  onSelected: (PlayerLevel l) => setState(() => _level = l),
                  padding: EdgeInsets.zero,
                ),
                const SizedBox(height: 20),
                Row(
                  children: <Widget>[
                    Expanded(child: Text(context.t('رقم القميص', 'Shirt number'), style: context.tLabel)),
                    UiStepper(
                      value: _number,
                      min: 1,
                      max: 99,
                      format: (int v) => '#$v',
                      decrementLabel: context.t('أنقص', 'Decrease'),
                      incrementLabel: context.t('زِد', 'Increase'),
                      onChanged: (int v) => setState(() => _number = v),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                UiSwitchTile(
                  icon: Icons.group_add_outlined,
                  title: context.t('أبحث عن فريق', 'Looking for a team'),
                  subtitle: context.t(
                    'يظهر ملفك للفرق التي تبحث عن لاعبين.',
                    'Teams recruiting players can find your profile.',
                  ),
                  value: _looking,
                  onChanged: (bool v) => setState(() => _looking = v),
                ),
                UiSectionHeader(
                  title: context.t('أين تلعب', 'Where you play'),
                  padding: const EdgeInsets.fromLTRB(0, 24, 0, 12),
                ),
                HomePlaceFields(
                  city: _city,
                  district: _district,
                  onChanged: (City c, Place? d) => setState(() => _moved = (c, d)),
                ),
                const SizedBox(height: 8),
                Text(
                  context.t(
                    'تظهر منطقتك للاعبين القريبين فقط، لا موقعك الدقيق.',
                    'Only your area is shown to nearby players, never your exact location.',
                  ),
                  style: context.tMutedSm.copyWith(color: p.mutedForeground),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: UiStickyBar(
          child: UiButton(
            label: context.t('حفظ التغييرات', 'Save changes'),
            variant: UiButtonVariant.gradient,
            size: UiButtonSize.lg,
            expand: true,
            loading: _busy,
            onPressed: dirty ? _save : null,
          ),
        ),
      ),
    );
  }
}

/// The picture with ways to change it or take it away.
class _PhotoRow extends StatelessWidget {
  const _PhotoRow({required this.name, required this.busy, required this.onChange, required this.onRemove});

  final String name;
  final bool busy;
  final VoidCallback onChange;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.directory],
      builder: (BuildContext context) {
        final UserProfile me = app.auth.me;
        return Row(
          children: <Widget>[
            Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Opacity(
                  opacity: busy ? 0.4 : 1,
                  child: UiAvatar(name: name, photo: me.photo, seed: me.id, size: 76),
                ),
                if (busy)
                  const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5)),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  UiButton(
                    label: me.photo == null
                        ? context.t('إضافة صورة', 'Add a photo')
                        : context.t('تغيير الصورة', 'Change photo'),
                    icon: Icons.photo_camera_outlined,
                    variant: UiButtonVariant.outline,
                    size: UiButtonSize.sm,
                    onPressed: busy ? null : onChange,
                  ),
                  if (me.photo != null)
                    UiButton(
                      label: context.t('إزالة', 'Remove'),
                      variant: UiButtonVariant.ghost,
                      size: UiButtonSize.sm,
                      onPressed: busy ? null : onRemove,
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
