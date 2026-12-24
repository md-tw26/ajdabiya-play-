import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/manage/my_pitches_screen.dart' show pitchStateBadge;
import 'package:ajdabiya_play/features/manage/pitch_day_tab.dart';
import 'package:ajdabiya_play/features/manage/pitch_figures_tab.dart';
import 'package:ajdabiya_play/features/manage/pitch_form_screen.dart';
import 'package:ajdabiya_play/features/manage/pitch_staff_tab.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:ajdabiya_play/state/pitch_manager.dart';

/// Running one pitch: its bookings day by day, its figures, and who works
/// there. Staff see the bookings; the owner also changes the pitch.
class ManagePitchScreen extends StatefulWidget {
  const ManagePitchScreen({super.key, required this.pitchId});

  final String pitchId;

  @override
  State<ManagePitchScreen> createState() => _ManagePitchScreenState();
}

class _ManagePitchScreenState extends State<ManagePitchScreen> {
  int _tab = 0;
  bool _busy = false;

  Future<void> _togglePause(Venue v) async {
    final bool pause = v.state == VenueState.active;
    final bool yes = await showUiConfirm(
      context,
      title: pause
          ? context.t('إيقاف الحجز مؤقتاً؟', 'Pause bookings?')
          : context.t('استئناف الحجز؟', 'Take bookings again?'),
      description: pause
          ? context.t(
              'لن يحجز أحد مواعيد جديدة. الحجوزات الحالية تبقى كما هي.',
              'Nobody can book new hours. The bookings you have stay.',
            )
          : context.t('يعود الملعب للظهور والحجز فوراً.', 'The pitch can be found and booked at once.'),
      confirmLabel: pause ? context.t('أوقف', 'Pause') : context.t('استأنف', 'Resume'),
      cancelLabel: context.t('رجوع', 'Back'),
    );
    if (!yes || !mounted) {
      return;
    }
    setState(() => _busy = true);
    final Outcome<void> r = await context.app.pitches.setPaused(v.id, paused: pause);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (!showFailure(context, r)) {
      UiToast.success(
        pause ? context.t('توقف الحجز', 'Bookings paused') : context.t('عاد الحجز', 'Taking bookings again'),
      );
    }
  }

  Widget _head(BuildContext context, Venue v, {required bool mine}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Row(
        children: <Widget>[
          pitchStateBadge(context, v.state),
          const Spacer(),
          UiButton(
            label: context.t('كما يراه اللاعبون', 'As players see it'),
            icon: Icons.visibility_outlined,
            variant: UiButtonVariant.ghost,
            size: UiButtonSize.sm,
            onPressed: () => openVenue(context, v.id),
          ),
        ],
      ),
      if (v.state == VenueState.pending) ...<Widget>[
        const SizedBox(height: 10),
        UiAlert(
          icon: Icons.hourglass_top_rounded,
          title: context.t('ملعبك قيد المراجعة', 'Your pitch is being reviewed'),
          description: context.t(
            'يظهر للاعبين ويستقبل الحجوزات بعد موافقة الفريق. يصلك إشعار.',
            'Players see it and can book once the team approves it. We will notify you.',
          ),
        ),
      ],
      if (mine && v.state != VenueState.pending) ...<Widget>[
        const SizedBox(height: 8),
        UiButton(
          label: v.state == VenueState.active
              ? context.t('إيقاف الحجز مؤقتاً', 'Pause bookings')
              : context.t('استئناف الحجز', 'Take bookings again'),
          icon: v.state == VenueState.active ? Icons.pause_rounded : Icons.play_arrow_rounded,
          variant: UiButtonVariant.outline,
          size: UiButtonSize.sm,
          loading: _busy,
          onPressed: () => _togglePause(v),
        ),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.pitches, app.directory],
      builder: (BuildContext context) {
        final ManagedPitch? pitch = app.pitches.pitch(widget.pitchId);
        final Venue? venue = app.directory.venue(widget.pitchId);
        if (pitch == null || venue == null) {
          return Scaffold(
            appBar: UiAppBar(title: context.t('إدارة الملعب', 'Manage pitch')),
            body: LoadOnce(
              load: app.pitches.loadPitches,
              child: LoadGate(
                load: app.pitches.load,
                retry: app.pitches.loadPitches,
                builder: (BuildContext context) => UiEmpty(
                  icon: Icons.stadium_outlined,
                  title: context.t('لا تدير هذا الملعب', 'You do not run this pitch'),
                ),
              ),
            ),
          );
        }
        final List<Widget> tabs = <Widget>[
          PitchDayTab(venue: venue),
          PitchFiguresTab(venue: venue),
          if (pitch.mine) PitchStaffTab(pitch: pitch),
        ];
        return Scaffold(
          appBar: UiAppBar(
            title: context.bi(venue.name),
            actions: <Widget>[
              if (pitch.mine)
                UiIconButton(
                  icon: Icons.edit_outlined,
                  tooltip: context.t('تعديل الملعب', 'Edit the pitch'),
                  onPressed: () => pushScreen<void>(context, PitchFormScreen(venue: venue)),
                ),
              const SizedBox(width: 4),
            ],
          ),
          body: UiMaxWidth(
            maxWidth: 640,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: <Widget>[
                _head(context, venue, mine: pitch.mine),
                const SizedBox(height: 14),
                UiTabs(
                  index: _tab.clamp(0, tabs.length - 1),
                  onChanged: (int i) => setState(() => _tab = i),
                  tabs: <UiTabItem>[
                    UiTabItem(label: context.t('الحجوزات', 'Bookings')),
                    UiTabItem(label: context.t('الأرقام', 'Figures')),
                    if (pitch.mine)
                      UiTabItem(label: context.t('الموظفون', 'Staff'), count: pitch.staff.length),
                  ],
                ),
                const SizedBox(height: 16),
                tabs[_tab.clamp(0, tabs.length - 1)],
              ],
            ),
          ),
        );
      },
    );
  }
}
