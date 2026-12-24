import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/text_utils.dart';
import 'package:ajdabiya_play/data/logic/profile_rules.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/home/post_widgets.dart' show directionOfText;
import 'package:ajdabiya_play/features/profile/follow_list_sheet.dart';
import 'package:ajdabiya_play/features/support/report_sheet.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/shared/widgets/follow_button.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

/// A page on the server that anyone can open.
String profileLink(BuildContext context, UserProfile user) =>
    '${context.app.address.base}/u/${user.username}';

Future<void> copyProfileLink(BuildContext context, UserProfile user) async {
  final String done = context.t('تم نسخ رابط الملف', 'Profile link copied');
  await Clipboard.setData(ClipboardData(text: profileLink(context, user)));
  UiToast.success(done);
}

/// Cover, picture, the three counts, name, bio, the facts and the buttons.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key, required this.user, required this.isMe});

  final UserProfile user;
  final bool isMe;

  static const double _cover = 112;
  static const double _avatar = 88;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final AppState app = context.app;
    final String name = user.displayName(arabic: context.isArabic);
    final bool online = !isMe && app.chat.isOnline(user.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: _cover + 52,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: _cover,
                child: DecoratedBox(
                  decoration: const BoxDecoration(gradient: AppGradients.brand),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          p.background.withValues(alpha: 0),
                          p.background.withValues(alpha: p.dark ? 0.55 : 0.25),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                start: 16,
                top: _cover - 44,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: p.background, shape: BoxShape.circle),
                  child: UiAvatar(
                    name: user.displayName(arabic: context.isArabic),
                    photo: user.photo,
                    seed: user.id,
                    size: _avatar,
                    online: online,
                  ),
                ),
              ),
              PositionedDirectional(
                start: 16 + _avatar + 8 + 12,
                end: 12,
                top: _cover + 4,
                child: Row(
                  children: <Widget>[
                    _Count(value: user.postsCount, label: context.t('منشور', 'Posts')),
                    _Count(
                      value: user.followers,
                      label: context.t('متابِع', 'Followers'),
                      onTap: () => showFollowList(context, userId: user.id),
                    ),
                    _Count(
                      value: user.following,
                      label: context.t('يتابع', 'Following'),
                      onTap: () => showFollowList(context, userId: user.id, startOnFollowing: true),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Flexible(
                    child: Text(name, style: context.tH3, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  if (user.verified) ...<Widget>[
                    const SizedBox(width: 6),
                    Icon(Icons.verified_rounded, size: 20, color: context.appColors.verified),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(ltr('@${user.username}'), style: context.tMuted),
                  if (user.isPrivate)
                    UiBadge(
                      context.t('حساب خاص', 'Private'),
                      variant: UiBadgeVariant.outline,
                      icon: Icons.lock_outline_rounded,
                      dense: true,
                    ),
                  if (user.followsMe && !isMe)
                    UiBadge(
                      context.t('يتابعك', 'Follows you'),
                      variant: UiBadgeVariant.secondary,
                      dense: true,
                    ),
                  if (user.role != AccountRole.player)
                    UiBadge(context.bi(user.role.label), variant: UiBadgeVariant.secondary, dense: true),
                  if (online)
                    Text(
                      context.t('متصل الآن', 'Online now'),
                      style: context.tMutedSm.copyWith(color: context.appColors.online),
                    ),
                ],
              ),
              if (user.bio.trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                Text(user.bio, style: context.tBody, textDirection: directionOfText(user.bio)),
              ],
              const SizedBox(height: 12),
              _Facts(user: user),
              const SizedBox(height: 14),
              if (isMe) _OwnActions(user: user) else _OtherActions(user: user),
              if (isMe && !app.auth.settings.showStats) ...<Widget>[
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Icon(Icons.visibility_off_outlined, size: 15, color: p.mutedForeground),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        context.t(
                          'إحصائياتك مخفية عن الآخرين (من الإعدادات).',
                          'Your stats are hidden from others (Settings).',
                        ),
                        style: context.tMutedSm,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.value, required this.label, this.onTap});

  final int value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: UiPressable(
        onTap: onTap,
        semanticLabel: '$value $label',
        builder: (BuildContext context, Set<WidgetState> s) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(compactCount(value), style: context.tTitle.copyWith(fontWeight: FontWeight.w800)),
              ),
              Text(label, style: context.tMutedSm, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}

/// Position, level, area, team and "looking for a team" as small chips.
class _Facts extends StatelessWidget {
  const _Facts({required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final Team? team = app.teams.byId(user.teamId);
    final XpLevel lv = levelFor(xpOf(user.stats));
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        UiBadge(
          '${user.position.code} · ${context.bi(user.position.label)}',
          variant: UiBadgeVariant.outline,
        ),
        if (!user.statsHidden)
          UiBadge(
            context.t(
              'المستوى ${lv.level} · ${context.bi(levelTitle(lv.level))}',
              'Level ${lv.level} · ${context.bi(levelTitle(lv.level))}',
            ),
            variant: UiBadgeVariant.outline,
            icon: Icons.bolt_rounded,
          ),
        if (context.bi(user.district).isNotEmpty)
          UiBadge(context.bi(user.district), variant: UiBadgeVariant.outline, icon: Icons.place_outlined),
        if (team != null)
          UiBadge(context.bi(team.name), variant: UiBadgeVariant.secondary, icon: Icons.shield_outlined),
        if (user.lookingForTeam)
          UiBadge(
            context.t('يبحث عن فريق', 'Looking for a team'),
            variant: UiBadgeVariant.success,
            icon: Icons.group_add_outlined,
          ),
      ],
    );
  }
}

class _OwnActions extends StatelessWidget {
  const _OwnActions({required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: UiButton(
            label: context.t('تعديل الملف الشخصي', 'Edit profile'),
            icon: Icons.edit_outlined,
            variant: UiButtonVariant.outline,
            expand: true,
            onPressed: () => openEditProfile(context),
          ),
        ),
        const SizedBox(width: 8),
        UiIconButton(
          icon: Icons.share_outlined,
          tooltip: context.t('مشاركة الملف', 'Share profile'),
          variant: UiButtonVariant.outline,
          onPressed: () => copyProfileLink(context, user),
        ),
      ],
    );
  }
}

enum _More { share, report, block }

class _OtherActions extends StatelessWidget {
  const _OtherActions({required this.user});

  final UserProfile user;

  Future<void> _onMore(BuildContext context, _More choice) async {
    final AppState app = context.app;
    switch (choice) {
      case _More.share:
        await copyProfileLink(context, user);
      case _More.report:
        if (requireAccount(context)) {
          await showReportSheet(
            context,
            target: context.t('هذا اللاعب', 'this player'),
            targetType: 'user',
            targetId: user.id,
          );
        }
      case _More.block:
        if (!requireAccount(context)) {
          return;
        }
        final bool blocked = app.social.isBlocked(user.id);
        if (blocked) {
          app.social.unblock(user.id);
          UiToast.success(context.t('أُلغي الحظر', 'Unblocked'));
          return;
        }
        final String name = user.displayName(arabic: context.isArabic);
        final String title = context.t('حظر $name؟', 'Block $name?');
        final String detail = context.t(
          'لن يتمكن من مراسلتك أو متابعتك، ولن يظهر لك في الاقتراحات.',
          'They will not be able to message or follow you, and will not show up in suggestions.',
        );
        final String yes = context.t('حظر', 'Block');
        final String no = context.t('إلغاء', 'Cancel');
        final String done = context.t('تم الحظر', 'Blocked');
        final bool sure = await showUiConfirm(
          context,
          title: title,
          description: detail,
          confirmLabel: yes,
          cancelLabel: no,
          destructive: true,
        );
        if (sure) {
          app.social.block(user.id);
          UiToast.info(done);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.social],
      builder: (BuildContext context) {
        final bool blocked = app.social.isBlocked(user.id);
        return Row(
          children: <Widget>[
            if (!blocked)
              Expanded(
                child: FollowButton(userId: user.id, size: UiButtonSize.md, expand: true),
              ),
            if (!blocked) const SizedBox(width: 8),
            Expanded(
              child: UiButton(
                label: context.t('مراسلة', 'Message'),
                icon: Icons.chat_bubble_outline_rounded,
                variant: UiButtonVariant.outline,
                expand: true,
                onPressed: blocked ? null : () => openDirectChat(context, user.id),
              ),
            ),
            const SizedBox(width: 8),
            UiMenuButton<_More>(
              tooltip: context.t('المزيد', 'More'),
              items: <UiMenuItem<_More>>[
                UiMenuItem<_More>(
                  value: _More.share,
                  label: context.t('نسخ رابط الملف', 'Copy profile link'),
                  icon: Icons.link_rounded,
                ),
                UiMenuItem<_More>(
                  value: _More.report,
                  label: context.t('الإبلاغ', 'Report'),
                  icon: Icons.flag_outlined,
                ),
                UiMenuItem<_More>(
                  value: _More.block,
                  label: blocked ? context.t('إلغاء الحظر', 'Unblock') : context.t('حظر', 'Block'),
                  icon: blocked ? Icons.lock_open_rounded : Icons.block_rounded,
                  destructive: !blocked,
                  dividerBefore: true,
                ),
              ],
              onSelected: (_More m) => _onMore(context, m),
            ),
          ],
        );
      },
    );
  }
}
