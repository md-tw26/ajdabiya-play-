import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// A mark from 1 to 10 for everyone I played with. Nobody sees who gave
/// which; the average moves the player's card.
Future<void> showRatePlayers(BuildContext context, MatchGame match) {
  return showUiSheet<void>(
    context,
    title: context.t('قيّم اللاعبين', 'Rate the players'),
    description: context.t(
      'من 1 إلى 10. لا يعرف أحد من أعطى أي درجة.',
      'From 1 to 10. Nobody sees who gave which mark.',
    ),
    builder: (BuildContext ctx) => _RateBody(match: match),
  );
}

class _RateBody extends StatefulWidget {
  const _RateBody({required this.match});

  final MatchGame match;

  @override
  State<_RateBody> createState() => _RateBodyState();
}

class _RateBodyState extends State<_RateBody> {
  Map<String, int>? _marks;
  Outcome<Map<String, int>>? _failed;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_load()));
  }

  Future<void> _load() async {
    if (!mounted) {
      return;
    }
    final Outcome<Map<String, int>> r = await context.app.matches.myMarks(widget.match.id);
    if (mounted) {
      setState(() {
        _marks = r.value;
        _failed = r.ok ? null : r;
      });
    }
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    final String done = context.t('شكراً على تقييمك', 'Thanks for rating');
    final Outcome<void> r = await context.app.matches.rate(widget.match.id, _marks!);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (!showFailure(context, r)) {
      Navigator.of(context).pop();
      UiToast.success(done);
    }
  }

  Widget _row(BuildContext context, UserProfile u, int? mark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          UiAvatar(
            name: u.displayName(arabic: context.isArabic),
            photo: u.photo,
            seed: u.id,
            size: 38,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  u.displayName(arabic: context.isArabic),
                  style: context.tLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  mark == null ? context.t('لم تقيّمه بعد', 'Not rated yet') : context.bi(u.position.label),
                  style: context.tMutedSm,
                ),
              ],
            ),
          ),
          if (mark == null)
            UiButton(
              label: context.t('قيّم', 'Rate'),
              icon: Icons.star_outline_rounded,
              variant: UiButtonVariant.outline,
              size: UiButtonSize.sm,
              onPressed: () => setState(() => _marks![u.id] = 7),
            )
          else ...<Widget>[
            Icon(Icons.star_rounded, size: 18, color: context.appColors.rating),
            const SizedBox(width: 4),
            UiStepper(
              value: mark,
              min: 1,
              max: 10,
              decrementLabel: context.t('أنقص', 'Less'),
              incrementLabel: context.t('أزد', 'More'),
              onChanged: (int v) => setState(() => _marks![u.id] = v),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final Map<String, int>? marks = _marks;
    if (marks == null) {
      return _failed == null
          ? const ListSkeleton(rows: 4, padding: EdgeInsets.zero)
          : FailureView(failure: _failed!.failure!, retry: _load);
    }
    final List<UserProfile> others = <UserProfile>[
      for (final String id in widget.match.playerIds)
        if (id != app.auth.myId) app.directory.user(id),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (others.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              context.t('لم يشارك غيرك في هذه المباراة.', 'Nobody else played in this match.'),
              style: context.tMuted,
              textAlign: TextAlign.center,
            ),
          ),
        for (final UserProfile u in others) _row(context, u, marks[u.id]),
        const SizedBox(height: 16),
        UiButton(
          label: context.t('حفظ التقييمات', 'Save ratings'),
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: marks.isEmpty ? null : _send,
        ),
      ],
    );
  }
}
