import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/explore/result_tiles.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/social_controller.dart' show PeopleList, SocialController;

/// Who follows [userId] and who they follow, in two tabs. Tapping a person
/// closes the sheet and opens their profile.
Future<void> showFollowList(BuildContext context, {required String userId, bool startOnFollowing = false}) {
  return showUiSheet<void>(
    context,
    scrollable: false,
    padding: EdgeInsets.zero,
    maxHeightFactor: 0.85,
    builder: (BuildContext ctx) => _FollowBody(userId: userId, startOnFollowing: startOnFollowing),
  );
}

class _FollowBody extends StatefulWidget {
  const _FollowBody({required this.userId, required this.startOnFollowing});

  final String userId;
  final bool startOnFollowing;

  @override
  State<_FollowBody> createState() => _FollowBodyState();
}

class _FollowBodyState extends State<_FollowBody> {
  late int _tab = widget.startOnFollowing ? 1 : 0;
  final TextEditingController _query = TextEditingController();

  Future<void> _load() async {
    final SocialController social = context.app.social;
    await Future.wait(<Future<void>>[
      social.loadPeople(widget.userId, followers: true),
      social.loadPeople(widget.userId, followers: false),
    ]);
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return LoadOnce(
      load: _load,
      child: Watch(
        on: <Listenable>[app.social, app.directory, _query],
        builder: (BuildContext context) {
          final UserProfile owner = app.directory.user(widget.userId);
          final PeopleList list = _tab == 0
              ? app.social.followersOf(widget.userId)
              : app.social.followingOf(widget.userId);
          final String q = _query.text.trim().toLowerCase();
          final List<UserProfile> source = list.ids.map(app.directory.find).nonNulls.toList();
          final List<UserProfile> shown = q.isEmpty
              ? source
              : source
                    .where(
                      (UserProfile u) =>
                          u.name.toLowerCase().contains(q) ||
                          u.nameEn.toLowerCase().contains(q) ||
                          u.username.toLowerCase().contains(q),
                    )
                    .toList();
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                child: Text(
                  owner.displayName(arabic: context.isArabic),
                  style: context.tTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              UiTabs(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                index: _tab,
                onChanged: (int i) => setState(() => _tab = i),
                tabs: <UiTabItem>[
                  UiTabItem(label: context.t('المتابِعون', 'Followers'), count: owner.followers),
                  UiTabItem(label: context.t('يتابع', 'Following'), count: owner.following),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: UiSearchField(
                  controller: _query,
                  hint: context.t('ابحث بالاسم أو @المستخدم', 'Search by name or @username'),
                ),
              ),
              Flexible(
                child: !list.ready
                    ? (list.failure == null
                          ? const ListSkeleton()
                          : FailureView(failure: list.failure!, retry: _load))
                    : shown.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: UiEmpty(
                          icon: Icons.people_outline_rounded,
                          title: q.isNotEmpty
                              ? context.t('لا نتائج', 'No results')
                              : (_tab == 0
                                    ? context.t('لا متابعين بعد', 'No followers yet')
                                    : context.t('لا يتابع أحداً بعد', 'Not following anyone yet')),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        padding: const EdgeInsets.only(bottom: 16),
                        itemCount: shown.length,
                        itemBuilder: (BuildContext context, int i) =>
                            PlayerTile(user: shown[i], onOpen: () => Navigator.of(context).pop()),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
