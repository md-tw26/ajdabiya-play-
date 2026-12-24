import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/pitch_manager.dart';

/// The last 30 days in numbers, and what is already booked ahead.
class PitchFiguresTab extends StatelessWidget {
  const PitchFiguresTab({super.key, required this.venue});

  final Venue venue;

  @override
  Widget build(BuildContext context) {
    final PitchManager pitches = context.app.pitches;
    Future<void> load() => pitches.loadFigures(venue.id);
    return LoadOnce(
      load: load,
      child: Watch(
        on: <Listenable>[pitches],
        builder: (BuildContext context) {
          final PitchFigures f = pitches.figures(venue.id);
          return LoadGate(
            load: f,
            retry: load,
            skeleton: const Column(
              children: <Widget>[
                UiSkeleton(height: 96, radius: 14),
                SizedBox(height: 12),
                UiSkeleton(height: 96, radius: 14),
              ],
            ),
            builder: (BuildContext context) => _grid(context, f),
          );
        },
      ),
    );
  }

  Widget _grid(BuildContext context, PitchFigures f) {
    Widget row(Widget a, Widget b) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(child: a),
          const SizedBox(width: 12),
          Expanded(child: b),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(context.t('آخر 30 يوماً', 'Last 30 days'), style: context.tTitle),
        const SizedBox(height: 10),
        row(
          _Figure(
            icon: Icons.event_available_outlined,
            value: '${f.bookings}',
            label: context.t('حجوزات من التطبيق', 'Bookings from the app'),
          ),
          _Figure(
            icon: Icons.person_off_outlined,
            value: '${f.noShows}',
            label: context.t('لم يحضروا', 'No-shows'),
          ),
        ),
        const SizedBox(height: 12),
        row(
          _Figure(
            icon: Icons.account_balance_wallet_outlined,
            value: context.fmtMoney(f.online),
            label: context.t('دُفع عبر التطبيق', 'Paid through the app'),
          ),
          _Figure(
            icon: Icons.payments_outlined,
            value: context.fmtMoney(f.cash),
            label: context.t('نقداً في الملعب', 'Cash at the pitch'),
          ),
        ),
        const SizedBox(height: 22),
        Text(context.t('القادم', 'Coming up'), style: context.tTitle),
        const SizedBox(height: 10),
        row(
          _Figure(
            icon: Icons.upcoming_outlined,
            value: '${f.ahead}',
            label: context.t('حجوزات من الغد', 'Bookings from tomorrow'),
          ),
          _Figure(
            icon: Icons.savings_outlined,
            value: context.fmtMoney(f.aheadMoney),
            label: context.t('قيمتها', 'Their value'),
          ),
        ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 20, color: p.primaryInk),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: context.tH3.copyWith(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 2),
          Text(label, style: context.tMutedSm, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
