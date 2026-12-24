import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/logic/profile_rules.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/home/composer_screen.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// "Your profile is 71% done" with the one next step and a button that does
/// it. Hidden once everything is filled in.
class CompletenessCard extends StatelessWidget {
  const CompletenessCard({super.key, required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final Completeness c = completenessOf(user, posts: user.postsCount, following: user.following);
    final ProfileTodo? next = c.next;
    if (next == null) {
      return const SizedBox.shrink();
    }
    final (String, String, IconData) step = switch (next) {
      ProfileTodo.bio => (
        context.t('أضف نبذة عنك', 'Add a short bio'),
        context.t('جملة تعرّف اللاعبين بك.', 'One line that tells players who you are.'),
        Icons.edit_note_rounded,
      ),
      ProfileTodo.nameEn => (
        context.t('أضف اسمك بالإنجليزية', 'Add your name in English'),
        context.t('ليجدك من يبحث بالإنجليزية.', 'So people using the app in English can find you.'),
        Icons.badge_outlined,
      ),
      ProfileTodo.team => (
        context.t('أخبر الفرق أنك تبحث عن فريق', 'Tell teams you want a team'),
        context.t('يظهر ملفك للفرق التي تجنّد لاعبين.', 'Recruiting teams can find your profile.'),
        Icons.group_add_outlined,
      ),
      ProfileTodo.firstPost => (
        context.t('انشر أول منشور', 'Share your first post'),
        context.t('صورة أو رأي أو دعوة لمباراة.', 'A photo, a thought or a match invite.'),
        Icons.add_photo_alternate_outlined,
      ),
      ProfileTodo.followPlayers => (
        context.t('تابع 3 لاعبين', 'Follow 3 players'),
        context.t('لتملأ صفحتك الرئيسية بمنشورات تهمّك.', 'To fill your feed with posts you care about.'),
        Icons.person_add_alt_1_rounded,
      ),
    };
    final String label = switch (next) {
      ProfileTodo.bio || ProfileTodo.nameEn => context.t('تعديل', 'Edit'),
      ProfileTodo.team => context.t('تفعيل', 'Turn on'),
      ProfileTodo.firstPost => context.t('انشر', 'Post'),
      ProfileTodo.followPlayers => context.t('اكتشف', 'Discover'),
    };

    Future<void> lookForTeam() async {
      final Outcome<void> r = await app.auth.saveProfile(lookingForTeam: true);
      if (context.mounted && !showFailure(context, r)) {
        UiToast.success(context.t('تم تفعيل «أبحث عن فريق»', '“Looking for a team” is on'));
      }
    }

    void act() {
      switch (next) {
        case ProfileTodo.bio:
        case ProfileTodo.nameEn:
          openEditProfile(context);
        case ProfileTodo.team:
          unawaited(lookForTeam());
        case ProfileTodo.firstPost:
          if (requireAccount(context)) {
            openComposer(context);
          }
        case ProfileTodo.followPlayers:
          app.tab.value = AppTab.explore;
      }
    }

    return UiCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  context.t('اكتمال الملف ${c.percent}%', 'Profile ${c.percent}% complete'),
                  style: context.tLabel,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          UiProgress(value: c.percent / 100, gradient: true, height: 6),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              UiIconBox(step.$3, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(step.$1, style: context.tLabel, maxLines: 2, overflow: TextOverflow.ellipsis),
                    Text(step.$2, style: context.tMutedSm, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              UiButton(label: label, size: UiButtonSize.sm, onPressed: act),
            ],
          ),
        ],
      ),
    );
  }
}

/// Owners and staff have a door to their pitches.
bool runsPitches(UserProfile user) =>
    user.role == AccountRole.venueOwner ||
    user.role == AccountRole.venueEmployee ||
    user.role == AccountRole.admin;

/// Four doors off your own profile: wallet, bookings, team, help.
class OwnShortcuts extends StatelessWidget {
  const OwnShortcuts({super.key, required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.wallet, app.teams],
      builder: (BuildContext context) {
        final bool hasTeam = app.teams.byId(user.teamId) != null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (runsPitches(user)) ...<Widget>[
              UiCard(
                onTap: () => openMyPitches(context),
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: <Widget>[
                    const UiIconBox(Icons.stadium_outlined, size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(context.t('إدارة ملاعبي', 'My pitches'), style: context.tTitle),
                          Text(
                            context.t('الحجوزات والنقود والمواعيد', 'Bookings, cash and hours'),
                            style: context.tMutedSm,
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: context.ui.mutedForeground),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: _Shortcut(
                      icon: Icons.account_balance_wallet_outlined,
                      label: context.t('المحفظة', 'Wallet'),
                      note: context.fmtMoney(app.wallet.balance),
                      onTap: () => openWallet(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Shortcut(
                      icon: Icons.event_available_outlined,
                      label: context.t('حجوزاتي', 'Bookings'),
                      onTap: () => openMyBookings(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Shortcut(
                      icon: Icons.shield_outlined,
                      label: hasTeam ? context.t('فريقي', 'My team') : context.t('الفرق', 'Teams'),
                      onTap: () {
                        if (hasTeam) {
                          openTeam(context, user.teamId!);
                        } else {
                          app.playSection.value = PlaySection.teams;
                          app.tab.value = AppTab.play;
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Shortcut(
                      icon: Icons.help_outline_rounded,
                      label: context.t('المساعدة', 'Help'),
                      onTap: () => openSupport(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.icon, required this.label, required this.onTap, this.note});

  final IconData icon;
  final String label;
  final String? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiCard(
      onTap: onTap,
      semanticLabel: note == null ? label : '$label $note',
      radius: UiRadius.lg + 2,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(icon, size: 22, color: p.foreground),
          const SizedBox(height: 6),
          Text(
            label,
            style: context.tLabel.copyWith(fontSize: 12.5),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
          if (note != null)
            Text(
              note!,
              style: context.tMutedSm.copyWith(fontSize: 11),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
        ],
      ),
    );
  }
}
