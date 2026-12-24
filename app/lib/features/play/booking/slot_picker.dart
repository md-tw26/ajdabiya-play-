import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/core/util/time_format.dart' show sameDay;
import 'package:ajdabiya_play/data/logic/booking_rules.dart';
import 'package:ajdabiya_play/data/logic/play_rules.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/booking_controller.dart';

/// A time somebody picked: when it starts and how long it lasts.
class SlotChoice {
  const SlotChoice(this.start, this.minutes);

  final DateTime start;
  final int minutes;

  DateTime get end => start.add(Duration(minutes: minutes));

  @override
  bool operator ==(Object other) => other is SlotChoice && other.start == start && other.minutes == minutes;

  @override
  int get hashCode => Object.hash(start, minutes);
}

String dayPartLabel(BuildContext context, DayPart p) => switch (p) {
  DayPart.morning => context.t('الصباح', 'Morning'),
  DayPart.afternoon => context.t('بعد الظهر', 'Afternoon'),
  DayPart.evening => context.t('المساء', 'Evening'),
  DayPart.night => context.t('الليل', 'Night'),
};

IconData dayPartIcon(DayPart p) => switch (p) {
  DayPart.morning => Icons.wb_sunny_outlined,
  DayPart.afternoon => Icons.light_mode_outlined,
  DayPart.evening => Icons.wb_twilight_rounded,
  DayPart.night => Icons.dark_mode_outlined,
};

/// Day strip, length chips and the hours of a pitch with what is free on each.
/// Tell the parent through [onChanged]; it gets null when nothing (or
/// nothing still free) is chosen.
class SlotPicker extends StatefulWidget {
  const SlotPicker({super.key, required this.venue, required this.onChanged, this.initial});

  final Venue venue;
  final ValueChanged<SlotChoice?> onChanged;
  final SlotChoice? initial;

  @override
  State<SlotPicker> createState() => _SlotPickerState();
}

class _SlotPickerState extends State<SlotPicker> {
  late final List<DateTime> _days = bookableDays(clockNow(), count: context.app.auth.rules.daysAhead + 1);
  late DateTime _day = widget.initial == null
      ? _days.first
      : _days.firstWhere((DateTime d) => sameDay(d, widget.initial!.start), orElse: () => _days.first);
  late int _minutes = widget.initial?.minutes ?? kBookingMinutes.first;
  DateTime? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initial?.start;
  }

  void _pick(DateTime? start) {
    setState(() => _selected = start);
    widget.onChanged(start == null ? null : SlotChoice(start, _minutes));
  }

  void _dropSelectionLater() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _selected != null) {
        _pick(null);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    return Watch(
      on: <Listenable>[app.booking],
      builder: (BuildContext context) {
        final List<SlotInfo> slots = app.booking
            .slotsFor(widget.venue, _day, _minutes)
            .where((SlotInfo s) => s.state != SlotState.past)
            .toList();
        final SlotInfo? chosen = _selected == null
            ? null
            : slots.where((SlotInfo s) => s.start == _selected).firstOrNull;
        if (_selected != null && (chosen == null || !chosen.selectable)) {
          _dropSelectionLater();
        }
        final List<(DayPart, List<SlotInfo>)> parts = groupByDayPart(slots, (SlotInfo s) => s.start);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(context.t('اليوم', 'Day'), style: context.tLabel),
            const SizedBox(height: 10),
            SizedBox(
              height: 78,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _days.length,
                separatorBuilder: (BuildContext c, int i) => const SizedBox(width: 8),
                itemBuilder: (BuildContext context, int i) => _DayCell(
                  day: _days[i],
                  selected: sameDay(_days[i], _day),
                  onTap: () {
                    setState(() => _day = _days[i]);
                    _pick(null);
                  },
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(context.t('مدة الحجز', 'Length'), style: context.tLabel),
            const SizedBox(height: 10),
            UiChipRow<int>(
              values: kBookingMinutes,
              labelOf: (int m) => context.fmtDuration(m),
              selected: _minutes,
              onSelected: (int m) {
                setState(() => _minutes = m);
                _pick(null);
              },
              padding: EdgeInsets.zero,
            ),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                Expanded(child: Text(context.t('الوقت', 'Time'), style: context.tLabel)),
                Text('${context.fmtWeekday(_day)} ${context.fmtDayMonth(_day)}', style: context.tMutedSm),
              ],
            ),
            const SizedBox(height: 10),
            if (!app.booking.hoursLoad.ready)
              app.booking.hoursLoad.failure == null
                  ? const Column(
                      children: <Widget>[
                        UiSkeleton(height: 46, radius: 10),
                        SizedBox(height: 8),
                        UiSkeleton(height: 46, radius: 10),
                      ],
                    )
                  : FailureView(failure: app.booking.hoursLoad.failure!, retry: app.booking.loadHours)
            else if (parts.isEmpty)
              UiAlert(
                icon: Icons.event_busy_rounded,
                title: context.t('لا مواعيد في هذا اليوم', 'No slots on this day'),
                description: context.t('جرّب يوماً آخر أو مدة أقصر.', 'Try another day or a shorter length.'),
              )
            else
              for (final (DayPart part, List<SlotInfo> list) in parts) ...<Widget>[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, top: 4),
                  child: Row(
                    children: <Widget>[
                      Icon(dayPartIcon(part), size: 16, color: p.mutedForeground),
                      const SizedBox(width: 6),
                      Text(dayPartLabel(context, part), style: context.tMutedSm),
                    ],
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final SlotInfo s in list)
                      _SlotChip(
                        info: s,
                        selected: _selected == s.start && s.selectable,
                        onTap: () => _pick(s.start),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
            if (app.booking.hoursLoad.ready && parts.isNotEmpty) const _Legend(),
          ],
        );
      },
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.selected, required this.onTap});

  final DateTime day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final bool today = sameDay(day, clockNow());
    final Color ink = selected ? p.primaryForeground : p.foreground;
    return Semantics(
      selected: selected,
      child: UiPressable(
        onTap: onTap,
        semanticLabel: '${context.fmtWeekday(day)} ${context.fmtDayMonth(day)}',
        builder: (BuildContext context, Set<WidgetState> s) => AnimatedContainer(
          duration: UiMotion.fast,
          width: 58,
          decoration: BoxDecoration(
            color: selected ? p.primary : (s.contains(WidgetState.hovered) ? p.accent : p.card),
            borderRadius: UiRadius.rLg,
            border: Border.all(color: selected ? p.primary : p.border),
            boxShadow: s.contains(WidgetState.focused) ? p.focusRing() : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                today ? context.t('اليوم', 'Today') : context.fmtWeekday(day, short: true),
                style: context.tMutedSm.copyWith(color: selected ? ink : p.mutedForeground),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                '${day.day}',
                style: context.tTitle.copyWith(color: ink, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlotChip extends StatelessWidget {
  const _SlotChip({required this.info, required this.selected, required this.onTap});

  final SlotInfo info;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final AppColors c = context.appColors;
    final SlotState state = info.state;
    final bool free = state == SlotState.free;
    final Color fill = selected
        ? p.primary
        : switch (state) {
            SlotState.mine => c.success.container,
            SlotState.free => p.card,
            _ => p.muted,
          };
    final Color ink = selected
        ? p.primaryForeground
        : switch (state) {
            SlotState.mine => c.success.onContainer,
            SlotState.free => p.foreground,
            _ => p.mutedForeground,
          };
    final String time = context.fmtClock(info.start);
    final String note = switch (state) {
      SlotState.booked => context.t('محجوز', 'Booked'),
      SlotState.mine => context.t('حجزك', 'Yours'),
      SlotState.held => context.t('قيد الحجز', 'On hold'),
      _ => '',
    };
    return Semantics(
      selected: selected,
      child: UiPressable(
        onTap: free ? onTap : null,
        semanticLabel: note.isEmpty ? time : '$time, $note',
        builder: (BuildContext context, Set<WidgetState> s) => AnimatedContainer(
          duration: UiMotion.fast,
          constraints: const BoxConstraints(minWidth: 88),
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: UiRadius.rLg,
            border: Border.all(color: selected ? p.primary : (free ? p.border : Colors.transparent)),
            boxShadow: s.contains(WidgetState.focused) ? p.focusRing() : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                time,
                style: context.tLabel.copyWith(
                  color: ink,
                  fontWeight: FontWeight.w700,
                  decoration: state == SlotState.booked ? TextDecoration.lineThrough : null,
                ),
              ),
              if (note.isNotEmpty)
                Text(note, style: context.tMutedSm.copyWith(color: ink, fontSize: 11, height: 1.1)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final AppColors c = context.appColors;
    Widget item(Color fill, Color? border, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(4),
            border: border == null ? null : Border.all(color: border),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: context.tMutedSm),
      ],
    );
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: <Widget>[
        item(p.card, p.border, context.t('متاح', 'Free')),
        item(p.primary, null, context.t('اخترته', 'Selected')),
        item(c.success.container, null, context.t('حجزك', 'Yours')),
        item(p.muted, null, context.t('غير متاح', 'Unavailable')),
      ],
    );
  }
}
