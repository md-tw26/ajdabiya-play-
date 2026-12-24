import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/logic/play_rules.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/play/teams/team_widgets.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/state/booking_controller.dart' show SlotInfo;
import 'package:ajdabiya_play/state/outcome.dart';

/// Challenge [target] to a match: pick a day and an hour, and a pitch if you
/// have one in mind. Only the captain and the vice captain can send one.
Future<void> showChallengeSheet(BuildContext context, Team target) {
  final AppState app = context.app;
  final Team? mine = app.teams.myTeam;
  if (mine == null || !app.teams.canManage(mine)) {
    UiToast.error(
      context.t('لا يمكنك إرسال تحدٍّ', 'You cannot send a challenge'),
      description: context.t(
        'القائد ونائبه فقط يتحدّون الفرق الأخرى.',
        'Only the captain and vice captain challenge other teams.',
      ),
    );
    return Future<void>.value();
  }
  return showUiSheet<void>(
    context,
    title: context.t('تحدَّ ${context.bi(target.name)}', 'Challenge ${context.bi(target.name)}'),
    builder: (BuildContext ctx) => _ChallengeForm(target: target),
  );
}

/// Answer a challenge with another time. The first one is closed and a new
/// one goes back to the other team.
Future<void> showCounterSheet(BuildContext context, Challenge challenge) {
  return showUiSheet<void>(
    context,
    title: context.t('اقترح وقتاً آخر', 'Suggest another time'),
    builder: (BuildContext ctx) => _CounterForm(challenge: challenge),
  );
}

/// A day strip and the hours that are free on it.
class _TimeChooser extends StatefulWidget {
  const _TimeChooser({required this.venueId, required this.onChanged});

  /// The pitch the match would be at, or empty when it is not decided.
  final String venueId;
  final ValueChanged<DateTime?> onChanged;

  @override
  State<_TimeChooser> createState() => _TimeChooserState();
}

class _TimeChooserState extends State<_TimeChooser> {
  static const List<int> _hours = <int>[17, 18, 19, 20, 21, 22, 23];

  late final List<DateTime> _days = bookableDays(clockNow(), count: 7);
  late DateTime _day = _days.first;
  DateTime? _picked;

  @override
  void didUpdateWidget(_TimeChooser old) {
    super.didUpdateWidget(old);
    if (old.venueId != widget.venueId && _picked != null) {
      _picked = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onChanged(null));
    }
  }

  List<DateTime> _options(AppState app) {
    final DateTime soon = clockNow().add(const Duration(minutes: 30));
    final Venue? venue = widget.venueId.isEmpty ? null : app.directory.venue(widget.venueId);
    if (venue != null) {
      return app.booking
          .slotsFor(venue, _day, 60)
          .where((SlotInfo s) => s.selectable)
          .map((SlotInfo s) => s.start)
          .toList();
    }
    return <DateTime>[
      for (final int h in _hours)
        if (DateTime(_day.year, _day.month, _day.day, h).isAfter(soon))
          DateTime(_day.year, _day.month, _day.day, h),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.booking],
      builder: (BuildContext context) {
        final List<DateTime> options = _options(app);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(context.t('اليوم', 'Day'), style: context.tLabel),
            const SizedBox(height: 10),
            UiChipRow<DateTime>(
              values: _days,
              labelOf: (DateTime d) => '${context.fmtWeekday(d, short: true)} ${d.day}',
              selected: _day,
              onSelected: (DateTime d) {
                setState(() {
                  _day = d;
                  _picked = null;
                });
                widget.onChanged(null);
              },
              padding: EdgeInsets.zero,
            ),
            const SizedBox(height: 16),
            Text(context.t('الساعة', 'Time'), style: context.tLabel),
            const SizedBox(height: 10),
            if (options.isEmpty)
              Text(
                context.t(
                  'لا مواعيد متاحة في هذا اليوم. جرّب يوماً آخر.',
                  'Nothing free on this day. Try another.',
                ),
                style: context.tMuted,
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final DateTime t in options)
                    UiChip(
                      label: context.fmtClock(t),
                      selected: _picked == t,
                      onTap: () {
                        setState(() => _picked = t);
                        widget.onChanged(t);
                      },
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _ChallengeForm extends StatefulWidget {
  const _ChallengeForm({required this.target});

  final Team target;

  @override
  State<_ChallengeForm> createState() => _ChallengeFormState();
}

class _ChallengeFormState extends State<_ChallengeForm> {
  final TextEditingController _message = TextEditingController();
  String _venueId = '';
  DateTime? _when;
  bool _busy = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final DateTime? when = _when;
    if (when == null) {
      return;
    }
    final String ok = context.t('أُرسل التحدّي', 'Challenge sent');
    final String note = context.t('سيردّ قائد الفريق قريباً.', 'Their captain will answer soon.');
    setState(() => _busy = true);
    final Outcome<Challenge> r = await context.app.matches.send(
      toTeamId: widget.target.id,
      when: when,
      venueId: _venueId.isEmpty ? null : _venueId,
      message: _message.text,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (!showFailure(context, r)) {
      Navigator.of(context).pop();
      UiToast.success(ok, description: note);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            TeamCrestOf(widget.target, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                teamRecordText(context, widget.target),
                style: context.tMuted,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        UiSelect<String>(
          value: _venueId,
          label: context.t('الملعب', 'Pitch'),
          sheetTitle: context.t('اختر الملعب', 'Choose a pitch'),
          leadingIcon: Icons.stadium_outlined,
          options: <UiSelectOption<String>>[
            UiSelectOption<String>(value: '', label: context.t('نتفق عليه لاحقاً', 'We agree on it later')),
            for (final Venue v in app.directory.venues)
              UiSelectOption<String>(
                value: v.id,
                label: context.bi(v.name),
                subtitle: '${v.type.code} · ${context.fmtMoney(v.pricePerHour)}',
              ),
          ],
          onChanged: (String id) => setState(() => _venueId = id),
        ),
        const SizedBox(height: 16),
        _TimeChooser(venueId: _venueId, onChanged: (DateTime? t) => setState(() => _when = t)),
        const SizedBox(height: 16),
        UiTextField(
          controller: _message,
          label: context.t('رسالة (اختياري)', 'Message (optional)'),
          hint: context.t(
            'مثال: مباراة ودّية ونتحدّاكم على الكأس.',
            'e.g. A friendly, and we fancy the cup.',
          ),
          minLines: 2,
          maxLines: 4,
          maxLength: 160,
          showCounter: true,
        ),
        const SizedBox(height: 16),
        UiButton(
          label: context.t('أرسل التحدّي', 'Send challenge'),
          icon: Icons.sports_mma_rounded,
          variant: UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _when == null ? null : _send,
        ),
      ],
    );
  }
}

class _CounterForm extends StatefulWidget {
  const _CounterForm({required this.challenge});

  final Challenge challenge;

  @override
  State<_CounterForm> createState() => _CounterFormState();
}

class _CounterFormState extends State<_CounterForm> {
  DateTime? _when;
  bool _busy = false;

  Future<void> _send() async {
    final DateTime? when = _when;
    if (when == null) {
      return;
    }
    final String ok = context.t('أُرسل الوقت المقترح', 'New time sent');
    setState(() => _busy = true);
    final Outcome<Challenge> r = await context.app.matches.counter(widget.challenge.id, when);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (!showFailure(context, r)) {
      Navigator.of(context).pop();
      UiToast.success(ok);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          context.t(
            'سنغلق هذا التحدّي ونرسل لهم الوقت الجديد.',
            'We close this challenge and send them the new time.',
          ),
          style: context.tMuted,
        ),
        const SizedBox(height: 16),
        _TimeChooser(
          venueId: widget.challenge.venueId ?? '',
          onChanged: (DateTime? t) => setState(() => _when = t),
        ),
        const SizedBox(height: 18),
        UiButton(
          label: context.t('أرسل الوقت المقترح', 'Send this time'),
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _when == null ? null : _send,
        ),
      ],
    );
  }
}
