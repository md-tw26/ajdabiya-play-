import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/shared/widgets/people_finder.dart';

/// A sheet to pick one player: the people you talk to and follow first, a
/// search over everyone. Resolves to the player's id, or null when dismissed.
Future<String?> showPersonPicker(BuildContext context, {required String title, String? description}) {
  return showUiSheet<String>(
    context,
    title: title,
    description: description,
    builder: (BuildContext ctx) => PeopleFinder(
      row: (BuildContext context, UserProfile u) => _PersonRow(
        person: u,
        online: context.app.chat.isOnline(u.id),
        onTap: () => Navigator.of(context).pop(u.id),
      ),
    ),
  );
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.person, required this.online, required this.onTap});

  final UserProfile person;
  final bool online;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String name = person.displayName(arabic: context.isArabic);
    return UiPressable(
      onTap: onTap,
      semanticLabel: name,
      builder: (BuildContext context, Set<WidgetState> s) => Container(
        color: s.contains(WidgetState.hovered) || s.contains(WidgetState.pressed)
            ? context.ui.accent.withValues(alpha: 0.6)
            : null,
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: <Widget>[
            UiAvatar(
              name: person.displayName(arabic: context.isArabic),
              photo: person.photo,
              seed: person.id,
              size: 44,
              online: online,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          name,
                          style: context.tLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (person.verified) ...<Widget>[
                        const SizedBox(width: 4),
                        Icon(Icons.verified_rounded, size: 15, color: context.ui.primaryInk),
                      ],
                    ],
                  ),
                  Text(
                    '${context.bi(person.position.label)} · ${context.bi(person.district)}',
                    style: context.tMutedSm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: context.ui.mutedForeground),
          ],
        ),
      ),
    );
  }
}
