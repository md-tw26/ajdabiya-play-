import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/features/home/story_canvas.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/shared/pick_media.dart';
import 'package:ajdabiya_play/shared/widgets/media_art.dart';
import 'package:ajdabiya_play/state/app_core.dart' show OutgoingFile;
import 'package:ajdabiya_play/state/outcome.dart';

/// A new story: a picture with a caption, a coloured text card, or a score.
/// It disappears after 24 hours.
Future<void> showAddStorySheet(BuildContext context) {
  if (!requireAccount(
    context,
    reason: context.t(
      'أنشئ حساباً لتشارك قصصك مع اللاعبين.',
      'Create an account to share stories with players.',
    ),
  )) {
    return Future<void>.value();
  }
  return showUiSheet<void>(
    context,
    title: context.t('قصة جديدة', 'New story'),
    description: context.t('تختفي بعد 24 ساعة.', 'Disappears after 24 hours.'),
    builder: (BuildContext ctx) => const _AddStoryBody(),
  );
}

class _AddStoryBody extends StatefulWidget {
  const _AddStoryBody();

  @override
  State<_AddStoryBody> createState() => _AddStoryBodyState();
}

class _AddStoryBodyState extends State<_AddStoryBody> {
  final TextEditingController _caption = TextEditingController();
  final TextEditingController _teamA = TextEditingController();
  final TextEditingController _teamB = TextEditingController();
  int _tab = 0;
  int _picture = 0;
  int _look = 0;
  int _scoreA = 0;
  int _scoreB = 0;
  bool _seeded = false;
  bool _busy = false;
  OutgoingFile? _photo;

  @override
  void initState() {
    super.initState();
    for (final TextEditingController c in <TextEditingController>[_caption, _teamA, _teamB]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_seeded) {
      _seeded = true;
      final Team? mine = context.app.teams.myTeam;
      if (mine != null) {
        _teamA.text = context.bi(mine.name);
      }
    }
  }

  @override
  void dispose() {
    _caption.dispose();
    _teamA.dispose();
    _teamB.dispose();
    super.dispose();
  }

  String get _scoreLine => '${_teamA.text.trim()} $_scoreA – $_scoreB ${_teamB.text.trim()}';

  StoryItem get _draft => StoryItem(
    id: 'draft',
    kind: switch (_tab) {
      0 => _photo == null ? StoryKind.pitch : StoryKind.photo,
      1 => StoryKind.gradient,
      _ => StoryKind.score,
    },
    at: clockNow(),
    caption: _caption.text.trim().isEmpty
        ? (_tab == 1 ? context.t('اكتب شيئاً…', 'Write something…') : null)
        : _caption.text.trim(),
    variant: _tab == 0 ? _picture : _look,
    scoreLine: _tab == 2
        ? (_teamA.text.trim().isEmpty && _teamB.text.trim().isEmpty
              ? context.t('فريق أ 0 – 0 فريق ب', 'Team A 0 – 0 Team B')
              : _scoreLine)
        : null,
  );

  bool get _valid => switch (_tab) {
    0 => true,
    1 => _caption.text.trim().isNotEmpty,
    _ => _teamA.text.trim().isNotEmpty && _teamB.text.trim().isNotEmpty,
  };

  Future<void> _pick() async {
    final OutgoingFile? photo = await pickPhoto(context);
    if (photo != null && mounted) {
      setState(() => _photo = photo);
    }
  }

  Future<void> _publish() async {
    if (!_valid || _busy) {
      return;
    }
    setState(() => _busy = true);
    final StoryItem d = _draft;
    final Outcome<void> r = await context.app.social.addStory(
      kind: d.kind,
      caption: _caption.text,
      variant: d.variant,
      scoreLine: d.kind == StoryKind.score ? _scoreLine : '',
      photo: d.kind == StoryKind.photo ? _photo : null,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (showFailure(context, r)) {
      return;
    }
    Navigator.of(context).pop();
    UiToast.success(
      context.t('تمت إضافة قصتك', 'Your story is up'),
      description: context.t('تظهر لمدة 24 ساعة.', 'It stays up for 24 hours.'),
    );
  }

  Widget _preview(BuildContext context) {
    final UiPalette p = context.ui;
    return Center(
      child: Container(
        width: 150,
        height: 220,
        decoration: BoxDecoration(
          borderRadius: UiRadius.rXl,
          border: Border.all(color: p.border),
        ),
        child: ClipRRect(
          borderRadius: UiRadius.rXl,
          child: StoryCanvas(item: _draft, compact: true, local: _tab == 0 ? _photo?.bytes : null),
        ),
      ),
    );
  }

  Widget _pictureTab(BuildContext context) {
    final UiPalette p = context.ui;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UiButton(
          label: _photo == null
              ? context.t('اختر صورة من هاتفك', 'Choose a photo')
              : context.t('تغيير الصورة', 'Change the photo'),
          icon: Icons.add_photo_alternate_outlined,
          variant: UiButtonVariant.outline,
          expand: true,
          onPressed: _pick,
        ),
        const SizedBox(height: 14),
        Text(context.t('أو خلفية جاهزة', 'Or a ready background'), style: context.tMutedSm),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: <Widget>[
            for (int i = 0; i < kMediaArtVariants; i++)
              UiPressable(
                onTap: () => setState(() {
                  _picture = i;
                  _photo = null;
                }),
                selected: _photo == null && _picture == i,
                semanticLabel: context.t('صورة ${i + 1}', 'Picture ${i + 1}'),
                builder: (BuildContext context, Set<WidgetState> s) => Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    borderRadius: UiRadius.rLg,
                    border: Border.all(
                      color: _photo == null && _picture == i ? p.primaryInk : p.border,
                      width: _photo == null && _picture == i ? 2.5 : 1,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(UiRadius.lg - 1),
                    child: MediaArt(variant: i),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        UiTextField(
          controller: _caption,
          label: context.t('تعليق (اختياري)', 'Caption (optional)'),
          maxLength: 80,
          showCounter: true,
        ),
      ],
    );
  }

  Widget _textTab(BuildContext context) {
    final UiPalette p = context.ui;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UiTextField(
          controller: _caption,
          label: context.t('النص', 'Text'),
          hint: context.t('ماذا يدور في بالك؟', "What's on your mind?"),
          minLines: 2,
          maxLines: 4,
          maxLength: 120,
          showCounter: true,
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: <Widget>[
            for (int i = 0; i < kStoryLooks; i++)
              UiPressable(
                onTap: () => setState(() => _look = i),
                selected: _look == i,
                semanticLabel: context.t('لون ${i + 1}', 'Colour ${i + 1}'),
                builder: (BuildContext context, Set<WidgetState> s) => Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: storyLookGradient(i),
                    border: Border.all(
                      color: _look == i ? p.foreground : p.border,
                      width: _look == i ? 2.5 : 1,
                    ),
                  ),
                  child: _look == i
                      ? const Icon(Icons.check_rounded, size: 20, color: Color(0xFFFFFFFF))
                      : null,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _scoreRow(
    BuildContext context, {
    required TextEditingController team,
    required String label,
    required int score,
    required ValueChanged<int> onScore,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(
          child: UiTextField(controller: team, label: label, maxLength: 24),
        ),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: UiStepper(
            value: score,
            onChanged: onScore,
            max: 30,
            decrementLabel: context.t('إنقاص', 'Decrease'),
            incrementLabel: context.t('زيادة', 'Increase'),
          ),
        ),
      ],
    );
  }

  Widget _scoreTab(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _scoreRow(
          context,
          team: _teamA,
          label: context.t('الفريق الأول', 'First team'),
          score: _scoreA,
          onScore: (int v) => setState(() => _scoreA = v),
        ),
        const SizedBox(height: 10),
        _scoreRow(
          context,
          team: _teamB,
          label: context.t('الفريق الثاني', 'Second team'),
          score: _scoreB,
          onScore: (int v) => setState(() => _scoreB = v),
        ),
        const SizedBox(height: 10),
        UiTextField(
          controller: _caption,
          label: context.t('تعليق (اختياري)', 'Caption (optional)'),
          maxLength: 60,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _preview(context),
        const SizedBox(height: 16),
        UiTabs(
          index: _tab,
          onChanged: (int i) => setState(() => _tab = i),
          tabs: <UiTabItem>[
            UiTabItem(label: context.t('صورة', 'Picture'), icon: Icons.image_outlined),
            UiTabItem(label: context.t('نص', 'Text'), icon: Icons.text_fields_rounded),
            UiTabItem(label: context.t('نتيجة', 'Score'), icon: Icons.scoreboard_outlined),
          ],
        ),
        const SizedBox(height: 16),
        switch (_tab) {
          0 => _pictureTab(context),
          1 => _textTab(context),
          _ => _scoreTab(context),
        },
        const SizedBox(height: 18),
        UiButton(
          label: context.t('نشر القصة', 'Share story'),
          variant: UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          loading: _busy,
          onPressed: _valid ? _publish : null,
        ),
      ],
    );
  }
}
