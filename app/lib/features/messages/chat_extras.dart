import 'dart:math' as math;

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/messages/inbox_widgets.dart' show ThreadAvatar;

/// "Today", "Yesterday", "Monday", or a date, between two days of messages.
class DaySeparator extends StatelessWidget {
  const DaySeparator({super.key, required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: context.ui.muted, borderRadius: BorderRadius.circular(99)),
          child: Text(context.fmtDay(day), style: context.tMutedSm),
        ),
      ),
    );
  }
}

/// Three dots that rise and fall while the other side is typing.
class TypingBubble extends StatefulWidget {
  const TypingBubble({super.key, required this.thread});

  final ChatThread thread;

  @override
  State<TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<TypingBubble> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final bool still = MediaQuery.disableAnimationsOf(context);
    final bool group = widget.thread.kind == ChatKind.team || widget.thread.kind == ChatKind.match;
    final UserProfile who = app.directory.user(widget.thread.typingBy ?? '');
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 2),
      child: Semantics(
        liveRegion: true,
        label: context.t('يكتب الآن', 'Typing'),
        child: Row(
          children: <Widget>[
            if (group) ...<Widget>[
              UiAvatar(
                name: who.displayName(arabic: context.isArabic),
                photo: who.photo,
                seed: who.id,
                size: 28,
              ),
              const SizedBox(width: 6),
            ],
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: p.muted,
                borderRadius: const BorderRadiusDirectional.only(
                  topStart: Radius.circular(4),
                  topEnd: Radius.circular(18),
                  bottomStart: Radius.circular(18),
                  bottomEnd: Radius.circular(18),
                ),
              ),
              child: AnimatedBuilder(
                animation: _anim,
                builder: (BuildContext context, Widget? child) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (int i = 0; i < 3; i++)
                      Padding(
                        padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
                        child: Opacity(
                          opacity: still
                              ? 0.6
                              : 0.3 + 0.7 * ((math.sin(2 * math.pi * (_anim.value - i * 0.16)) + 1) / 2),
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(color: p.mutedForeground, shape: BoxShape.circle),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A conversation with nothing in it yet: who it is, and a few ways to
/// break the ice with one tap.
class EmptyChat extends StatelessWidget {
  const EmptyChat({super.key, required this.thread, required this.onSent});

  final ChatThread thread;
  final VoidCallback onSent;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final String title = app.chat.titleOf(thread, arabic: context.isArabic);
    final UserProfile person = app.directory.user(app.chat.otherId(thread) ?? '');
    final List<String> openers = <String>[
      context.t('السلام عليكم 👋', 'Hey! 👋'),
      context.t('جاهز للعب اليوم؟ ⚽', 'Up for a game today? ⚽'),
      context.t('وين نلتقي؟', 'Where shall we meet?'),
      context.t('متاح لمباراة هذا الأسبوع؟', 'Free for a match this week?'),
    ];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ThreadAvatar(thread: thread, size: 84),
            const SizedBox(height: 14),
            Text(title, style: context.tH3, textAlign: TextAlign.center),
            if (thread.kind == ChatKind.direct) ...<Widget>[
              const SizedBox(height: 2),
              Text(
                '${context.bi(person.position.label)} · ${context.bi(person.city)}',
                style: context.tMuted,
              ),
            ],
            const SizedBox(height: 16),
            Text(context.t('ابدأ المحادثة بتحية', 'Start with a hello'), style: context.tMuted),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final String text in openers)
                  UiChip(
                    label: text,
                    selected: false,
                    onTap: () {
                      app.chat.send(thread.id, text: text);
                      onSent();
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
