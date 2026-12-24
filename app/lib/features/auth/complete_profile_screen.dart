import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/geo.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/auth/auth_widgets.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/widgets/home_place_fields.dart';
import 'package:ajdabiya_play/shared/widgets/position_picker.dart';
import 'package:ajdabiya_play/shared/widgets/username_field.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// The football profile, asked once right after sign-up. Every answer can be
/// changed later; "Later" gives the account a temporary username.
class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final GlobalKey<UsernameFieldState> _usernameKey = GlobalKey<UsernameFieldState>();
  final TextEditingController _username = TextEditingController();
  final TextEditingController _nameEn = TextEditingController();
  final TextEditingController _bio = TextEditingController();

  PlayPosition _position = PlayPosition.mid;
  PreferredFoot _foot = PreferredFoot.right;
  PlayerLevel _level = PlayerLevel.intermediate;
  City? _chosen;
  Place? _district;
  bool _lookingForTeam = true;
  bool _busy = false;

  /// The first city of the list (where the app starts) until they pick another.
  City? get _city => _chosen ?? context.app.directory.cities.firstOrNull;

  @override
  void dispose() {
    _username.dispose();
    _nameEn.dispose();
    _bio.dispose();
    super.dispose();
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
    final String welcome = context.t('أهلاً بك في أجدابيا بلاي!', 'Welcome to AjdabiyaPlay!');
    final Outcome<void> r = await context.app.auth.saveProfile(
      username: _username.text,
      nameEn: _nameEn.text,
      position: _position,
      foot: _foot,
      level: _level,
      cityId: _city?.id,
      districtId: _district?.id,
      bio: _bio.text,
      lookingForTeam: _lookingForTeam,
      finish: true,
    );
    if (r.ok) {
      UiToast.success(welcome);
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (r.code == 'username_taken') {
      _usernameKey.currentState?.markTaken();
      _form.currentState!.validate();
    } else {
      toastFailure(context, r.failure!);
    }
  }

  Future<void> _skip() async {
    setState(() => _busy = true);
    final Outcome<void> r = await context.app.auth.skipProfile();
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (showFailure(context, r)) {
      return;
    }
    UiToast.info(
      context.t('أكملها وقتما شئت', 'Finish it whenever you like'),
      description: context.t('ستجد ذلك في «تعديل الملف الشخصي».', 'You will find it under “Edit profile”.'),
    );
  }

  Widget _label(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: context.tLabel),
  );

  @override
  Widget build(BuildContext context) {
    final UserProfile me = context.app.auth.me;
    final String first = me.name.trim().split(' ').first;
    return AuthScaffold(
      maxWidth: 460,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              UiAvatar(
                name: me.displayName(arabic: context.isArabic),
                photo: me.photo,
                seed: me.id,
                size: 64,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.t('مرحباً $first!', 'Welcome, $first!'),
                      style: context.tH3,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.t(
                        'أخبرنا عن لعبك لنقترح عليك مباريات وفرقاً تناسبك.',
                        'Tell us how you play so we can suggest matches and teams.',
                      ),
                      style: context.tMuted,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                UsernameField(key: _usernameKey, controller: _username),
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
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _label(context, context.t('مركزك المفضل', 'Your position')),
          PositionPicker(value: _position, onChanged: (PlayPosition p) => setState(() => _position = p)),
          const SizedBox(height: 20),
          _label(context, context.t('القدم المفضلة', 'Preferred foot')),
          UiChipRow<PreferredFoot>(
            values: PreferredFoot.values,
            labelOf: (PreferredFoot f) => context.bi(f.label),
            selected: _foot,
            onSelected: (PreferredFoot f) => setState(() => _foot = f),
            padding: EdgeInsets.zero,
          ),
          const SizedBox(height: 20),
          _label(context, context.t('مستواك', 'Your level')),
          UiChipRow<PlayerLevel>(
            values: PlayerLevel.values,
            labelOf: (PlayerLevel l) => context.bi(l.label),
            selected: _level,
            onSelected: (PlayerLevel l) => setState(() => _level = l),
            padding: EdgeInsets.zero,
          ),
          const SizedBox(height: 20),
          HomePlaceFields(
            city: _city,
            district: _district,
            onChanged: (City city, Place? district) => setState(() {
              _chosen = city;
              _district = district;
            }),
          ),
          const SizedBox(height: 16),
          UiTextField(
            controller: _bio,
            label: context.t('نبذة عنك', 'About you'),
            hint: context.t(
              'مثال: مهاجم أحب اللعب الخماسي مساءً',
              'e.g. Striker who loves evening five-a-side',
            ),
            maxLines: 3,
            minLines: 2,
            maxLength: 120,
            showCounter: true,
          ),
          const SizedBox(height: 8),
          UiSwitchTile(
            icon: Icons.group_add_outlined,
            title: context.t('أبحث عن فريق', 'Looking for a team'),
            subtitle: context.t(
              'يظهر ملفك للفرق التي تبحث عن لاعبين.',
              'Teams recruiting players can find your profile.',
            ),
            value: _lookingForTeam,
            onChanged: (bool v) => setState(() => _lookingForTeam = v),
          ),
          const SizedBox(height: 24),
          UiButton(
            label: context.t('حفظ والبدء', 'Save and start'),
            variant: UiButtonVariant.gradient,
            size: UiButtonSize.lg,
            expand: true,
            loading: _busy,
            onPressed: _save,
          ),
          const SizedBox(height: 8),
          Center(
            child: UiButton(
              label: context.t('لاحقاً', 'Later'),
              variant: UiButtonVariant.ghost,
              onPressed: _busy ? null : _skip,
            ),
          ),
        ],
      ),
    );
  }
}
