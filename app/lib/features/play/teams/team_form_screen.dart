import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/logic/play_rules.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/play/teams/team_screen.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/pick_media.dart';
import 'package:ajdabiya_play/shared/widgets/team_crest.dart';
import 'package:ajdabiya_play/state/app_core.dart' show OutgoingFile;
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:ajdabiya_play/state/team_controller.dart';

/// Create a team, or change the one you run: name, crest colour, a few words
/// about it and which positions it is looking for.
class TeamFormScreen extends StatefulWidget {
  const TeamFormScreen({super.key, this.team});

  /// Null to create a team.
  final Team? team;

  @override
  State<TeamFormScreen> createState() => _TeamFormScreenState();
}

class _TeamFormScreenState extends State<TeamFormScreen> {
  static const int _shortMin = 2;
  static const int _shortMax = 4;

  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _short = TextEditingController();
  final TextEditingController _bio = TextEditingController();
  late int _color = widget.team?.colorValue ?? kTeamColors.first;
  late bool _recruiting = widget.team?.recruiting ?? true;
  late final Set<PlayPosition> _needs = <PlayPosition>{...?widget.team?.needs};

  /// Once the person types their own short name it stops following the name.
  late bool _shortEdited = widget.team != null;
  bool _ready = false;
  bool _busy = false;
  OutgoingFile? _crest;
  bool _crestRemoved = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) {
      return;
    }
    // The language is only known from here on, not in initState.
    _ready = true;
    final Team? t = widget.team;
    if (t != null) {
      _name.text = context.bi(t.name);
      _short.text = t.shortName;
      _bio.text = t.bio;
    }
    _name.addListener(_onName);
    _short.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _short.dispose();
    _bio.dispose();
    super.dispose();
  }

  void _onName() {
    if (!_shortEdited) {
      final String next = shortNameFrom(_name.text);
      if (next != _short.text) {
        _short.text = next;
      }
    }
    setState(() {});
  }

  String? _nameError(String? value) {
    final String v = (value ?? '').trim();
    if (!validTeamName(v)) {
      return context.t(
        'الاسم من $kTeamNameMin إلى $kTeamNameMax حرفاً',
        'The name needs $kTeamNameMin to $kTeamNameMax characters',
      );
    }
    final String lower = v.toLowerCase();
    final bool taken = context.app.teams.teams.any(
      (Team t) =>
          t.id != widget.team?.id &&
          (t.name.ar.trim().toLowerCase() == lower || t.name.en.trim().toLowerCase() == lower),
    );
    return taken ? context.t('هذا الاسم مستخدم لفريق آخر', 'Another team already has this name') : null;
  }

  String? _shortError(String? value) {
    final int n = (value ?? '').trim().runes.length;
    if (n < _shortMin || n > _shortMax) {
      return context.t(
        'الاختصار من $_shortMin إلى $_shortMax أحرف',
        'The tag needs $_shortMin to $_shortMax characters',
      );
    }
    return null;
  }

  Future<void> _pickCrest() async {
    final OutgoingFile? photo = await pickPhoto(context);
    if (photo != null && mounted) {
      setState(() {
        _crest = photo;
        _crestRemoved = false;
      });
    }
  }

  Future<void> _submit() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) {
      return;
    }
    final TeamController teams = context.app.teams;
    final Team? existing = widget.team;
    final List<PlayPosition> needs = _recruiting
        ? (PlayPosition.values.where(_needs.contains).toList())
        : const <PlayPosition>[];
    final NavigatorState nav = Navigator.of(context);
    setState(() => _busy = true);
    final Outcome<Team> r = existing == null
        ? await teams.create(
            name: _name.text,
            shortName: _short.text,
            colorValue: _color,
            bio: _bio.text,
            recruiting: _recruiting,
            needs: needs,
            crest: _crest,
          )
        : await teams.update(
            existing,
            name: _name.text,
            shortName: _short.text,
            colorValue: _color,
            bio: _bio.text,
            recruiting: _recruiting,
            needs: needs,
            crest: _crest,
            removeCrest: _crestRemoved,
          );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (showFailure(context, r)) {
      return;
    }
    if (existing != null) {
      UiToast.success(context.t('حُفظت التغييرات', 'Changes saved'));
      nav.pop();
      return;
    }
    UiToast.success(
      context.t('تم إنشاء الفريق', 'Team created'),
      description: context.t(
        'ادعُ لاعبيك وتحدَّ الفرق الأخرى.',
        'Invite your players and challenge other teams.',
      ),
    );
    await nav.pushReplacement(
      MaterialPageRoute<void>(builder: (BuildContext c) => TeamScreen(teamId: r.value!.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final bool editing = widget.team != null;
    final String title = editing
        ? context.t('تعديل الفريق', 'Edit team')
        : context.t('فريق جديد', 'New team');
    if (!editing && app.teams.myTeam != null) {
      return Scaffold(
        appBar: UiAppBar(title: title),
        body: UiEmpty(
          icon: Icons.shield_outlined,
          title: context.t('أنت في فريق بالفعل', 'You are already in a team'),
          description: context.t(
            'يمكن للاعب أن يكون في فريق واحد. غادر فريقك الحالي لتنشئ آخر.',
            'A player can be in one team. Leave your team to create another.',
          ),
          action: UiButton(label: context.t('رجوع', 'Back'), onPressed: () => Navigator.of(context).pop()),
        ),
      );
    }
    final String shortText = _short.text.trim();
    final String initial = shortText.isEmpty ? '؟' : String.fromCharCode(shortText.runes.first);
    return Scaffold(
      appBar: UiAppBar(title: title),
      body: UiMaxWidth(
        maxWidth: 560,
        child: Form(
          key: _form,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: <Widget>[
              Center(
                child: _crest == null
                    ? TeamCrest(
                        initial: initial,
                        color: Color(_color),
                        photo: _crestRemoved ? null : widget.team?.crest?.thumb,
                        size: 76,
                      )
                    : ClipRRect(
                        borderRadius: UiRadius.rLg,
                        child: Image.memory(_crest!.bytes, width: 76, height: 84, fit: BoxFit.cover),
                      ),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: <Widget>[
                  UiButton(
                    label: context.t('شعار من صورة', 'Use a picture'),
                    icon: Icons.add_photo_alternate_outlined,
                    variant: UiButtonVariant.outline,
                    size: UiButtonSize.sm,
                    onPressed: _pickCrest,
                  ),
                  if (_crest != null || (widget.team?.crest != null && !_crestRemoved))
                    UiButton(
                      label: context.t('إزالة الصورة', 'Remove'),
                      variant: UiButtonVariant.ghost,
                      size: UiButtonSize.sm,
                      onPressed: () => setState(() {
                        _crest = null;
                        _crestRemoved = widget.team?.crest != null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Center(
                child: Text(
                  _name.text.trim().isEmpty ? context.t('اسم فريقك', 'Your team name') : _name.text.trim(),
                  style: context.tTitle,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 22),
              UiTextFormField(
                controller: _name,
                label: context.t('اسم الفريق', 'Team name'),
                hint: context.t('مثال: نسور أجدابيا', 'e.g. Ajdabiya Eagles'),
                maxLength: kTeamNameMax,
                required: true,
                textInputAction: TextInputAction.next,
                validator: _nameError,
              ),
              const SizedBox(height: 14),
              UiTextFormField(
                controller: _short,
                label: context.t('الاختصار على الشعار', 'Crest tag'),
                description: context.t('حروف قليلة تظهر في الجداول.', 'A few letters shown in tables.'),
                maxLength: _shortMax,
                required: true,
                textInputAction: TextInputAction.next,
                onChanged: (String v) => _shortEdited = true,
                validator: _shortError,
              ),
              const SizedBox(height: 18),
              Text(context.t('لون الشعار', 'Crest colour'), style: context.tLabel),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: <Widget>[
                  for (final int c in kTeamColors)
                    _ColorDot(
                      color: Color(c),
                      selected: c == _color,
                      onTap: () => setState(() => _color = c),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              UiTextFormField(
                controller: _bio,
                label: context.t('نبذة عن الفريق (اختياري)', 'About the team (optional)'),
                hint: context.t('متى تلعبون؟ وما روح الفريق؟', 'When do you play? What is the spirit?'),
                minLines: 3,
                maxLines: 5,
                maxLength: 200,
                showCounter: true,
              ),
              const SizedBox(height: 10),
              UiCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Column(
                  children: <Widget>[
                    UiSwitchTile(
                      icon: Icons.person_add_alt_1_rounded,
                      title: context.t('نبحث عن لاعبين', 'We are recruiting'),
                      subtitle: context.t(
                        'يظهر فريقك لمن يبحثون عن فريق.',
                        'Your team shows up for players looking for one.',
                      ),
                      value: _recruiting,
                      onChanged: (bool v) => setState(() => _recruiting = v),
                    ),
                    if (_recruiting) ...<Widget>[
                      Divider(height: 1, color: p.border),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(
                              context.t('المراكز المطلوبة', 'Positions you need'),
                              style: context.tMutedSm,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: <Widget>[
                                for (final PlayPosition pos in PlayPosition.values)
                                  UiChip(
                                    label: context.bi(pos.label),
                                    selected: _needs.contains(pos),
                                    onTap: () => setState(() {
                                      if (!_needs.remove(pos)) {
                                        _needs.add(pos);
                                      }
                                    }),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: UiStickyBar(
        child: UiButton(
          label: editing
              ? context.t('حفظ التغييرات', 'Save changes')
              : context.t('أنشئ الفريق', 'Create team'),
          variant: UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _submit,
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color, required this.selected, required this.onTap});

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiPressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: context.t('لون', 'Colour'),
      builder: (BuildContext context, Set<WidgetState> s) => AnimatedContainer(
        duration: UiMotion.fast,
        width: 40,
        height: 40,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: selected ? p.foreground : Colors.transparent, width: 2),
          boxShadow: s.contains(WidgetState.focused) ? p.focusRing() : null,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: selected ? const Icon(Icons.check_rounded, size: 18, color: Colors.white) : null,
        ),
      ),
    );
  }
}
