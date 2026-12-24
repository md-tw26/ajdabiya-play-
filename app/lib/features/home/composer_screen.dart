import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/home/composer_fields.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/pick_media.dart';
import 'package:ajdabiya_play/state/app_core.dart' show OutgoingFile;
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:ajdabiya_play/state/social_controller.dart' show TrendingTag;

/// What the person is writing.
enum ComposerKind { text, photo, clip, recruit, result, poll }

/// Opens the composer. Completes with the new post, or null if the person
/// closed it.
Future<Post?> openComposer(BuildContext context, {ComposerKind kind = ComposerKind.text}) {
  return Navigator.of(context).push<Post>(
    MaterialPageRoute<Post>(
      fullscreenDialog: true,
      builder: (BuildContext context) => ComposerScreen(initialKind: kind),
    ),
  );
}

/// The "new post" screen: a note, a photo, a clip, a call for players, a
/// match result or a poll.
class ComposerScreen extends StatefulWidget {
  const ComposerScreen({super.key, this.initialKind = ComposerKind.text});

  final ComposerKind initialKind;

  @override
  State<ComposerScreen> createState() => _ComposerScreenState();
}

class _ComposerScreenState extends State<ComposerScreen> {
  final TextEditingController _text = TextEditingController();
  final RecruitDraft _recruit = RecruitDraft();
  final ResultDraft _result = ResultDraft();
  final PollDraft _poll = PollDraft();
  late ComposerKind _kind = widget.initialKind;
  OutgoingFile? _photo;
  OutgoingFile? _clip;
  int _cover = 0;
  bool _seeded = false;
  bool _sending = false;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_seeded) {
      _seeded = true;
      _result.teamA = context.app.teams.myTeam?.id;
      if (_result.teamA case final String mine) {
        unawaited(context.app.teams.loadTeam(mine).then((_) => _redraw()));
      }
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _poll.dispose();
    super.dispose();
  }

  void _redraw() {
    if (mounted) {
      setState(() {});
    }
  }

  bool get _dirty =>
      _text.text.trim().isNotEmpty ||
      _photo != null ||
      _clip != null ||
      _poll.filled.isNotEmpty ||
      _recruit.venueId != null ||
      _result.teamB != null;

  String? _problem(BuildContext context) {
    final DateTime now = clockNow();
    return switch (_kind) {
      ComposerKind.text =>
        _text.text.trim().isEmpty ? context.t('اكتب شيئاً لتنشره.', 'Write something to post.') : null,
      ComposerKind.photo => _photo == null ? context.t('اختر صورة.', 'Choose a photo.') : null,
      ComposerKind.clip => _clip == null ? context.t('اختر مقطعاً.', 'Choose a clip.') : null,
      ComposerKind.recruit =>
        _recruit.venueId == null
            ? context.t('اختر الملعب.', 'Choose a pitch.')
            : (_recruit.when(now).isBefore(now)
                  ? context.t('اختر وقتاً قادماً.', 'Pick a time in the future.')
                  : null),
      ComposerKind.result =>
        _result.teamA == null || _result.teamB == null
            ? context.t('اختر الفريقين.', 'Pick both teams.')
            : (_result.teamA == _result.teamB
                  ? context.t('اختر فريقين مختلفين.', 'Pick two different teams.')
                  : null),
      ComposerKind.poll =>
        _text.text.trim().isEmpty
            ? context.t('اكتب السؤال.', 'Write the question.')
            : (_poll.filled.length < 2
                  ? context.t('أضف خيارين على الأقل.', 'Add at least two options.')
                  : (_poll.hasDuplicates
                        ? context.t('يجب أن تختلف الخيارات.', 'Options must be different.')
                        : null)),
    };
  }

  Future<void> _pick() async {
    if (_kind == ComposerKind.clip) {
      final OutgoingFile? clip = await pickClip(context);
      if (clip != null && mounted) {
        setState(() => _clip = clip);
      }
    } else {
      final OutgoingFile? photo = await pickPhoto(context);
      if (photo != null && mounted) {
        setState(() => _photo = photo);
      }
    }
  }

  void _onProgress(double part) {
    if (mounted && (part - _progress).abs() > 0.02) {
      setState(() => _progress = part);
    }
  }

  Future<void> _publish() async {
    if (_sending || _problem(context) != null) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _progress = 0;
    });
    final AppState app = context.app;
    String nameOf(String? teamId) => app.teams.byId(teamId)?.name.ar ?? '';
    final Outcome<Post> r = await app.social.publish(
      kind: switch (_kind) {
        ComposerKind.text => PostKind.text,
        ComposerKind.photo => PostKind.image,
        ComposerKind.clip => PostKind.highlight,
        ComposerKind.recruit => PostKind.recruit,
        ComposerKind.result => PostKind.result,
        ComposerKind.poll => PostKind.poll,
      },
      text: _text.text,
      media: switch (_kind) {
        ComposerKind.photo => _photo,
        ComposerKind.clip => _clip,
        _ => null,
      },
      mediaVariant: _cover,
      pollOptions: _poll.filled,
      pollDays: _poll.days,
      recruit: _kind != ComposerKind.recruit
          ? null
          : RecruitInfo(
              position: _recruit.position,
              spots: _recruit.spots,
              when: _recruit.when(clockNow()),
              venueId: _recruit.venueId!,
              pricePerPlayer: _recruit.price,
            ),
      result: _kind != ComposerKind.result
          ? null
          : MatchResultInfo(
              teamA: nameOf(_result.teamA),
              teamB: nameOf(_result.teamB),
              scoreA: _result.scoreA,
              scoreB: _result.scoreB,
              mvpId: _result.mvpId,
              venueId: _result.venueId,
            ),
      onProgress: _onProgress,
    );
    if (!mounted) {
      return;
    }
    setState(() => _sending = false);
    if (!showFailure(context, r)) {
      Navigator.of(context).pop(r.value);
    }
  }

  Future<void> _confirmDiscard() async {
    final bool discard = await showUiConfirm(
      context,
      title: context.t('تجاهل المنشور؟', 'Discard this post?'),
      description: context.t('ستفقد ما كتبته.', 'What you wrote will be lost.'),
      confirmLabel: context.t('تجاهل', 'Discard'),
      cancelLabel: context.t('متابعة الكتابة', 'Keep editing'),
      destructive: true,
    );
    if (discard && mounted) {
      Navigator.of(context).pop();
    }
  }

  String _kindLabel(BuildContext context, ComposerKind k) => switch (k) {
    ComposerKind.text => context.t('منشور', 'Post'),
    ComposerKind.photo => context.t('صورة', 'Photo'),
    ComposerKind.clip => context.t('مقطع', 'Clip'),
    ComposerKind.recruit => context.t('لاعب مطلوب', 'Player wanted'),
    ComposerKind.result => context.t('نتيجة', 'Result'),
    ComposerKind.poll => context.t('استطلاع', 'Poll'),
  };

  IconData _kindIcon(ComposerKind k) => switch (k) {
    ComposerKind.text => Icons.edit_note_rounded,
    ComposerKind.photo => Icons.image_outlined,
    ComposerKind.clip => Icons.play_circle_outline_rounded,
    ComposerKind.recruit => Icons.person_add_alt_1_outlined,
    ComposerKind.result => Icons.scoreboard_outlined,
    ComposerKind.poll => Icons.poll_outlined,
  };

  String _textLabel(BuildContext context) => switch (_kind) {
    ComposerKind.text => context.t('ماذا يحدث في الملعب؟', "What's happening on the pitch?"),
    ComposerKind.photo || ComposerKind.clip => context.t('اكتب تعليقاً', 'Write a caption'),
    ComposerKind.recruit => context.t('تفاصيل إضافية (اختياري)', 'More details (optional)'),
    ComposerKind.result => context.t(
      'علّق على المباراة (اختياري)',
      'Say something about the match (optional)',
    ),
    ComposerKind.poll => context.t('السؤال', 'Question'),
  };

  String _textHint(BuildContext context) => switch (_kind) {
    ComposerKind.recruit => context.t('مباراة ودية، أحضر قميصك…', 'Friendly game, bring your own shirt…'),
    ComposerKind.poll => context.t('من أفضل لاعب هذا الأسبوع؟', 'Who was the best player this week?'),
    _ => context.t('استخدم #وسم و@اسم_المستخدم', 'Use #hashtags and @usernames'),
  };

  void _addTag(String tag) {
    final String t = _text.text;
    if (t.contains(tag)) {
      return;
    }
    final String next = t.trim().isEmpty ? '$tag ' : '${t.trimRight()} $tag ';
    _text.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  Widget _author(BuildContext context, AppState app) {
    final UserProfile me = app.auth.me;
    final UiPalette p = context.ui;
    return Row(
      children: <Widget>[
        UiAvatar(
          name: me.displayName(arabic: context.isArabic),
          photo: me.photo,
          seed: me.id,
          size: 44,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                me.displayName(arabic: context.isArabic),
                style: context.tLabel.copyWith(fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Row(
                children: <Widget>[
                  Icon(
                    me.isPrivate ? Icons.lock_outline_rounded : Icons.public_rounded,
                    size: 14,
                    color: p.mutedForeground,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    me.isPrivate ? context.t('لمتابعيك', 'Your followers') : context.t('للجميع', 'Everyone'),
                    style: context.tMutedSm,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tags(BuildContext context, AppState app) {
    final List<TrendingTag> tags = app.social.trending(limit: 6);
    if (tags.isEmpty) {
      return const SizedBox.shrink();
    }
    final UiPalette p = context.ui;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(context.t('وسوم رائجة', 'Trending tags'), style: context.tMutedSm),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final TrendingTag t in tags)
                UiPressable(
                  onTap: () => _addTag(t.tag),
                  semanticLabel: t.tag,
                  builder: (BuildContext context, Set<WidgetState> s) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: s.contains(WidgetState.hovered) ? p.accent : p.subtle,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: p.border),
                    ),
                    child: Text(
                      t.tag,
                      style: context.tSmall.copyWith(color: p.primaryInk, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kindFields(BuildContext context) {
    return switch (_kind) {
      ComposerKind.recruit => RecruitFields(draft: _recruit, onChanged: _redraw),
      ComposerKind.result => ResultFields(draft: _result, onChanged: _redraw),
      ComposerKind.poll => PollFields(draft: _poll, onChanged: _redraw),
      _ => const SizedBox.shrink(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final String? problem = _problem(context);
    final bool media = _kind == ComposerKind.photo || _kind == ComposerKind.clip;
    final bool hasFields =
        _kind == ComposerKind.recruit || _kind == ComposerKind.result || _kind == ComposerKind.poll;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) {
          _confirmDiscard();
        }
      },
      child: Scaffold(
        appBar: UiAppBar(
          title: context.t('منشور جديد', 'New post'),
          leading: UiIconButton(
            icon: Icons.close_rounded,
            tooltip: context.t('إغلاق', 'Close'),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          actions: <Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: UiButton(
                label: context.t('نشر', 'Post'),
                variant: UiButtonVariant.gradient,
                size: UiButtonSize.sm,
                loading: _sending,
                onPressed: problem == null ? _publish : null,
              ),
            ),
          ],
        ),
        body: UiMaxWidth(
          maxWidth: 560,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.only(top: 14, bottom: 40),
            children: <Widget>[
              UiChipRow<ComposerKind>(
                values: ComposerKind.values,
                selected: _kind,
                labelOf: (ComposerKind k) => _kindLabel(context, k),
                iconOf: _kindIcon,
                onSelected: (ComposerKind k) => setState(() => _kind = k),
              ),
              Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 0), child: _author(context, app)),
              if (media)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: MediaField(
                    clip: _kind == ComposerKind.clip,
                    file: _kind == ComposerKind.clip ? _clip : _photo,
                    cover: _cover,
                    onPick: () => unawaited(_pick()),
                    onRemove: () => setState(() => _kind == ComposerKind.clip ? _clip = null : _photo = null),
                    onCover: (int i) => setState(() => _cover = i),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: UiTextField(
                  controller: _text,
                  label: _textLabel(context),
                  hint: _textHint(context),
                  minLines: _kind == ComposerKind.text ? 5 : 2,
                  maxLines: 12,
                  maxLength: 500,
                  showCounter: true,
                  autofocus: _kind == ComposerKind.text,
                ),
              ),
              if (hasFields)
                Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: _kindFields(context)),
              if (_kind != ComposerKind.poll) _tags(context, app),
              if (problem != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.info_outline_rounded, size: 16, color: context.ui.mutedForeground),
                      const SizedBox(width: 8),
                      Expanded(child: Text(problem, style: context.tMutedSm)),
                    ],
                  ),
                ),
              if (_sending && media)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        context.t(
                          'جارٍ الرفع ${(_progress * 100).round()}%',
                          'Uploading ${(_progress * 100).round()}%',
                        ),
                        style: context.tMutedSm,
                      ),
                      const SizedBox(height: 6),
                      UiProgress(value: _progress, gradient: true),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: UiButton(
                  label: context.t('نشر', 'Post'),
                  variant: UiButtonVariant.gradient,
                  size: UiButtonSize.lg,
                  expand: true,
                  loading: _sending,
                  onPressed: problem == null ? _publish : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
