import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';

/// A status: always a word and an icon, never color alone.
///
/// The quiet chip ([StatusColors.container]) goes inside cards and lists; the
/// [solid] one (the brand value, with dark text) goes over photos and in
/// calendars.
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.status,
    required this.label,
    required this.icon,
    this.solid = false,
  });

  final StatusColors status;
  final String label;
  final IconData icon;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final Color background = solid ? status.solid : status.container;
    final Color foreground = solid ? status.onSolid : status.onContainer;
    return _Chip(background: background, foreground: foreground, label: label, icon: icon);
  }
}

/// A chip with no status, such as "booked today".
class NeutralChip extends StatelessWidget {
  const NeutralChip({super.key, required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = context.appColors;
    return _Chip(
      background: colors.surfaceHighest,
      foreground: colors.textSecondary,
      label: label,
      icon: icon,
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.background, required this.foreground, required this.label, this.icon});

  final Color background;
  final Color foreground;
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: ShapeDecoration(color: background, shape: const StadiumBorder()),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[Icon(icon, size: 14, color: foreground), const SizedBox(width: 5)],
          Text(
            label,
            maxLines: 1,
            style: TextStyle(color: foreground, fontSize: 12, height: 1.3, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
