import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/messages/person_picker_sheet.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:ajdabiya_play/state/pitch_manager.dart';

/// Who works at the pitch. They see the bookings and take the cash; price,
/// hours and people stay with the owner.
class PitchStaffTab extends StatefulWidget {
  const PitchStaffTab({super.key, required this.pitch});

  final ManagedPitch pitch;

  @override
  State<PitchStaffTab> createState() => _PitchStaffTabState();
}

class _PitchStaffTabState extends State<PitchStaffTab> {
  bool _busy = false;

  Future<void> _add() async {
    final String? id = await showPersonPicker(
      context,
      title: context.t('أضف موظفاً', 'Add someone'),
      description: context.t('ابحث عن حسابه في التطبيق.', 'Find their account in the app.'),
    );
    if (id == null || !mounted) {
      return;
    }
    final UserProfile person = context.app.directory.user(id);
    final String name = person.displayName(arabic: context.isArabic);
    final String done = context.t('أُضيف $name', '$name was added');
    setState(() => _busy = true);
    final Outcome<void> r = await context.app.pitches.addStaff(widget.pitch.id, person.username);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (!showFailure(context, r)) {
      UiToast.success(done);
    }
  }

  Future<void> _remove(UserProfile person) async {
    final String name = person.displayName(arabic: context.isArabic);
    final bool yes = await showUiConfirm(
      context,
      title: context.t('إزالة $name؟', 'Remove $name?'),
      description: context.t('لن يرى حجوزات الملعب بعد الآن.', 'They no longer see the bookings.'),
      confirmLabel: context.t('أزله', 'Remove'),
      cancelLabel: context.t('رجوع', 'Back'),
      destructive: true,
    );
    if (!yes || !mounted) {
      return;
    }
    final Outcome<void> r = await context.app.pitches.removeStaff(widget.pitch.id, person.id);
    if (mounted && !showFailure(context, r)) {
      UiToast.info(context.t('أُزيل $name', '$name was removed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final List<UserProfile> staff = widget.pitch.staff.map(app.directory.user).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          context.t(
            'يرى الموظفون الحجوزات ويسجّلون النقود ويغلقون المواعيد. لا يغيّرون السعر ولا بيانات الملعب.',
            'Staff see the bookings, note the cash and close hours. They cannot change the price or the pitch.',
          ),
          style: context.tMuted,
        ),
        const SizedBox(height: 14),
        if (staff.isNotEmpty) ...<Widget>[
          UiGroup(
            children: <Widget>[
              for (final UserProfile u in staff)
                UiItem(
                  leading: UiAvatar(
                    name: u.displayName(arabic: context.isArabic),
                    photo: u.photo,
                    seed: u.id,
                    size: 40,
                  ),
                  title: u.displayName(arabic: context.isArabic),
                  subtitle: ltr('@${u.username}'),
                  trailing: UiIconButton(
                    icon: Icons.person_remove_outlined,
                    tooltip: context.t('إزالة', 'Remove'),
                    size: UiButtonSize.sm,
                    onPressed: () => _remove(u),
                  ),
                  onTap: () => openProfile(context, u.id),
                ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        UiButton(
          label: context.t('أضف موظفاً', 'Add someone'),
          icon: Icons.person_add_alt_1_rounded,
          variant: UiButtonVariant.outline,
          expand: true,
          loading: _busy,
          onPressed: _add,
        ),
      ],
    );
  }
}
