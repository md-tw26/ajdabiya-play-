import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/manage/pitch_form_screen.dart';
import 'package:ajdabiya_play/shared/venue_text.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/shared/widgets/media_view.dart';
import 'package:ajdabiya_play/state/pitch_manager.dart';

/// "Approved", "waiting for approval" or "paused".
UiBadge pitchStateBadge(BuildContext context, VenueState s) => switch (s) {
  VenueState.active => UiBadge(
    context.t('يستقبل الحجوزات', 'Taking bookings'),
    variant: UiBadgeVariant.success,
    dense: true,
  ),
  VenueState.pending => UiBadge(
    context.t('بانتظار الموافقة', 'Waiting for approval'),
    variant: UiBadgeVariant.warning,
    dense: true,
  ),
  VenueState.paused => UiBadge(
    context.t('متوقف مؤقتاً', 'Paused'),
    variant: UiBadgeVariant.secondary,
    dense: true,
  ),
};

/// The pitches the person owns or works at.
class MyPitchesScreen extends StatelessWidget {
  const MyPitchesScreen({super.key});

  void _add(BuildContext context) => pushScreen<void>(context, const PitchFormScreen());

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Scaffold(
      appBar: UiAppBar(title: context.t('إدارة ملاعبي', 'My pitches')),
      body: LoadOnce(
        load: app.pitches.loadPitches,
        child: Watch(
          on: <Listenable>[app.pitches, app.directory, app.auth],
          builder: (BuildContext context) {
            final AccountRole role = app.auth.me.role;
            final bool owner = role == AccountRole.venueOwner || role == AccountRole.admin;
            final List<ManagedPitch> list = app.pitches.pitches;
            return LoadGate(
              load: app.pitches.load,
              retry: app.pitches.loadPitches,
              skeleton: const ListSkeleton(rows: 3, square: true),
              builder: (BuildContext context) => UiMaxWidth(
                maxWidth: 640,
                child: RefreshIndicator(
                  onRefresh: app.pitches.loadPitches,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    children: <Widget>[
                      if (list.isEmpty)
                        UiEmpty(
                          icon: Icons.stadium_outlined,
                          title: context.t('لا ملاعب بعد', 'No pitches yet'),
                          description: owner
                              ? context.t(
                                  'أضف ملعبك. يراجعه الفريق ثم يظهر للاعبين.',
                                  'Add your pitch. The team reviews it, then players can see it.',
                                )
                              : context.t(
                                  'سيظهر هنا الملعب الذي يضيفك صاحبه إلى فريق عمله.',
                                  'A pitch shows up here once its owner adds you to the staff.',
                                ),
                        )
                      else
                        for (final ManagedPitch m in list)
                          if (app.directory.venue(m.id) case final Venue v)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _PitchCard(pitch: m, venue: v),
                            ),
                      if (owner) ...<Widget>[
                        const SizedBox(height: 4),
                        UiButton(
                          label: context.t('أضف ملعباً', 'Add a pitch'),
                          icon: Icons.add_rounded,
                          variant: list.isEmpty ? UiButtonVariant.gradient : UiButtonVariant.outline,
                          size: UiButtonSize.lg,
                          expand: true,
                          onPressed: () => _add(context),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PitchCard extends StatelessWidget {
  const _PitchCard({required this.pitch, required this.venue});

  final ManagedPitch pitch;
  final Venue venue;

  @override
  Widget build(BuildContext context) {
    final String name = context.bi(venue.name);
    return UiCard(
      padding: const EdgeInsets.all(12),
      onTap: () => openManagePitch(context, venue.id),
      semanticLabel: name,
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: UiRadius.rLg,
            child: SizedBox(width: 72, height: 72, child: PitchPicture(venue)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(name, style: context.tTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  '${venuePlace(context, venue)} · ${venue.type.code}',
                  style: context.tMutedSm,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: <Widget>[
                    pitchStateBadge(context, venue.state),
                    if (!pitch.mine)
                      UiBadge(context.t('موظف', 'Staff'), variant: UiBadgeVariant.outline, dense: true),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.ui.mutedForeground),
        ],
      ),
    );
  }
}
