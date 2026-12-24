import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/features/home/composer_screen.dart';

/// The box at the top of the feed: "what's happening on the pitch?" and the
/// shortcuts to the kinds of post players make most.
class ComposeBar extends StatelessWidget {
  const ComposeBar({super.key, required this.onCompose});

  final void Function(ComposerKind kind) onCompose;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    return Watch(
      on: <Listenable>[app.auth, app.directory],
      builder: (BuildContext context) {
        final bool guest = app.auth.isGuest;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  UiAvatar(
                    name: guest ? '?' : app.auth.me.displayName(arabic: context.isArabic),
                    photo: guest ? null : app.auth.me.photo,
                    seed: guest ? 'guest' : app.auth.myId,
                    size: 42,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: UiPressable(
                      onTap: () => onCompose(ComposerKind.text),
                      semanticLabel: context.t('منشور جديد', 'New post'),
                      builder: (BuildContext context, Set<WidgetState> s) => Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        alignment: AlignmentDirectional.centerStart,
                        decoration: BoxDecoration(
                          color: s.contains(WidgetState.hovered) ? p.accent : p.subtle,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: p.border),
                          boxShadow: s.contains(WidgetState.focused) ? p.focusRing() : const <BoxShadow>[],
                        ),
                        child: Text(
                          context.t('ماذا يحدث في الملعب؟', "What's happening on the pitch?"),
                          style: context.tBody.copyWith(color: p.mutedForeground),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  UiIconButton(
                    icon: Icons.image_outlined,
                    tooltip: context.t('صورة', 'Photo'),
                    onPressed: () => onCompose(ComposerKind.photo),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    _Shortcut(
                      icon: Icons.person_add_alt_1_outlined,
                      label: context.t('لاعب مطلوب', 'Player wanted'),
                      onTap: () => onCompose(ComposerKind.recruit),
                    ),
                    const SizedBox(width: 8),
                    _Shortcut(
                      icon: Icons.scoreboard_outlined,
                      label: context.t('نتيجة مباراة', 'Match result'),
                      onTap: () => onCompose(ComposerKind.result),
                    ),
                    const SizedBox(width: 8),
                    _Shortcut(
                      icon: Icons.poll_outlined,
                      label: context.t('استطلاع', 'Poll'),
                      onTap: () => onCompose(ComposerKind.poll),
                    ),
                    const SizedBox(width: 8),
                    _Shortcut(
                      icon: Icons.play_circle_outline_rounded,
                      label: context.t('مقطع', 'Clip'),
                      onTap: () => onCompose(ComposerKind.clip),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return UiButton(
      label: label,
      icon: icon,
      variant: UiButtonVariant.outline,
      size: UiButtonSize.sm,
      onPressed: onTap,
    );
  }
}
