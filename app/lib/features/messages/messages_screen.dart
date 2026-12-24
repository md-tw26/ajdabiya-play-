import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/messages/chat_screen.dart';
import 'package:ajdabiya_play/features/messages/inbox_widgets.dart';
import 'package:ajdabiya_play/features/messages/person_picker_sheet.dart';
import 'package:ajdabiya_play/features/messages/thread_actions.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/widgets/brand_mark.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/chat_controller.dart' show InboxFilter;
import 'package:ajdabiya_play/state/outcome.dart';

/// The fourth tab: every conversation, searchable and filterable. On a wide
/// screen the open chat sits beside the list.
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final TextEditingController _q = TextEditingController();
  InboxFilter _filter = InboxFilter.all;

  /// The conversation open beside the list on a wide screen.
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _q.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _open(ChatThread t) {
    if (context.isWide) {
      setState(() => _selectedId = t.id);
    } else {
      openChat(context, t.id);
    }
  }

  Future<void> _openWith(String userId) async {
    final Outcome<ChatThread> r = await context.app.chat.openDirect(userId);
    if (mounted && !showFailure(context, r)) {
      _open(r.value!);
    }
  }

  Future<void> _startNew() async {
    final String? id = await showPersonPicker(
      context,
      title: context.t('رسالة جديدة', 'New message'),
      description: context.t('اختر لاعباً لتبدأ المحادثة.', 'Pick a player to start talking.'),
    );
    if (id == null || !mounted) {
      return;
    }
    await _openWith(id);
  }

  String _filterLabel(BuildContext context, InboxFilter f, int unread, int requests) {
    final String base = switch (f) {
      InboxFilter.all => context.t('الكل', 'All'),
      InboxFilter.unread => context.t('غير المقروءة', 'Unread'),
      InboxFilter.direct => context.t('الأفراد', 'People'),
      InboxFilter.groups => context.t('المجموعات', 'Groups'),
      InboxFilter.requests => context.t('الطلبات', 'Requests'),
    };
    final int n = switch (f) {
      InboxFilter.unread => unread,
      InboxFilter.requests => requests,
      _ => 0,
    };
    return n > 0 ? '$base ($n)' : base;
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.auth, app.chat, app.directory, app.social],
      builder: (BuildContext context) {
        if (app.auth.isGuest) {
          return _GuestMessages(onSignIn: app.auth.signOut);
        }
        final UiPalette p = context.ui;
        final Widget inbox = _inbox(context);
        if (!context.isWide) {
          return UiMaxWidth(child: inbox);
        }
        final bool open = _selectedId != null && app.chat.thread(_selectedId!) != null;
        return Row(
          children: <Widget>[
            Container(
              width: 380,
              decoration: BoxDecoration(
                border: BorderDirectional(end: BorderSide(color: p.border)),
              ),
              child: inbox,
            ),
            Expanded(
              child: open
                  ? ChatView(key: ValueKey<String>(_selectedId!), threadId: _selectedId!, embedded: true)
                  : _NoChatSelected(onNew: _startNew),
            ),
          ],
        );
      },
    );
  }

  // ------------------------------------------------------------------ inbox --

  Widget _inbox(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final bool searching = _q.text.trim().isNotEmpty;
    final List<ChatThread> threads = app.chat.inbox(filter: _filter, query: _q.text);
    final int requests = app.chat.requestCount;
    final int unreadThreads = app.chat.inbox(filter: InboxFilter.unread).length;
    final bool browsing = _filter == InboxFilter.all && !searching;
    final bool showStrip = browsing && app.chat.activeNow.isNotEmpty;
    final bool showRequests = browsing && requests > 0;
    final bool showNotice = _filter == InboxFilter.requests && threads.isNotEmpty;
    final int headers = (showStrip ? 1 : 0) + (showRequests ? 1 : 0) + (showNotice ? 1 : 0);

    return Scaffold(
      backgroundColor: p.background,
      appBar: UiAppBar(
        title: context.t('الرسائل', 'Messages'),
        automaticallyImplyLeading: false,
        actions: <Widget>[
          UiIconButton(
            icon: Icons.edit_square,
            tooltip: context.t('رسالة جديدة', 'New message'),
            onPressed: _startNew,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: UiTextField(
              controller: _q,
              hint: context.t('ابحث في المحادثات', 'Search conversations'),
              leading: const Icon(Icons.search_rounded),
              textInputAction: TextInputAction.search,
              trailing: searching
                  ? UiIconButton(
                      icon: Icons.close_rounded,
                      tooltip: context.t('مسح', 'Clear'),
                      size: UiButtonSize.sm,
                      onPressed: _q.clear,
                    )
                  : null,
            ),
          ),
          UiChipRow<InboxFilter>(
            values: InboxFilter.values,
            labelOf: (InboxFilter f) => _filterLabel(context, f, unreadThreads, requests),
            selected: _filter,
            onSelected: (InboxFilter f) => setState(() => _filter = f),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: LoadGate(
              load: app.chat.inboxLoad,
              retry: app.chat.loadInbox,
              skeleton: const ListSkeleton(rows: 8),
              builder: (BuildContext context) => threads.isEmpty
                  ? _empty(context, searching)
                  : RefreshIndicator(
                      onRefresh: app.chat.loadInbox,
                      child: ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.only(bottom: 16),
                        itemCount: threads.length + headers,
                        itemBuilder: (BuildContext context, int i) {
                          int at = i;
                          if (showStrip) {
                            if (at == 0) {
                              return ActiveNowStrip(onOpen: (UserProfile u) => _openWith(u.id));
                            }
                            at -= 1;
                          }
                          if (showRequests) {
                            if (at == 0) {
                              return _RequestsRow(
                                count: requests,
                                onTap: () => setState(() => _filter = InboxFilter.requests),
                              );
                            }
                            at -= 1;
                          }
                          if (showNotice) {
                            if (at == 0) {
                              return Padding(
                                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                                child: UiAlert(
                                  title: context.t('طلبات المراسلة', 'Message requests'),
                                  description: context.t(
                                    'رسائل من لاعبين لا تتابعهم. لا تظهر في قائمتك حتى تقبلها.',
                                    'Messages from players you do not follow. They stay here until you accept.',
                                  ),
                                  icon: Icons.mark_email_unread_outlined,
                                ),
                              );
                            }
                            at -= 1;
                          }
                          final ChatThread t = threads[at];
                          return ThreadTile(
                            key: ValueKey<String>(t.id),
                            thread: t,
                            selected: context.isWide && t.id == _selectedId,
                            onTap: () => _open(t),
                            onMore: () => showThreadActions(
                              context,
                              t,
                              onDeleted: () {
                                if (_selectedId == t.id) {
                                  setState(() => _selectedId = null);
                                }
                              },
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(BuildContext context, bool searching) {
    if (searching) {
      return UiEmpty(
        icon: Icons.search_off_rounded,
        title: context.t('لا نتائج', 'No results'),
        description: context.t(
          'لا محادثة تطابق "${_q.text.trim()}". جرّب اسماً آخر.',
          'No conversation matches "${_q.text.trim()}". Try another name.',
        ),
        action: UiButton(
          label: context.t('رسالة جديدة', 'New message'),
          variant: UiButtonVariant.outline,
          icon: Icons.edit_square,
          onPressed: _startNew,
        ),
      );
    }
    return switch (_filter) {
      InboxFilter.unread => UiEmpty(
        icon: Icons.done_all_rounded,
        title: context.t('لا رسائل غير مقروءة', 'You are all caught up'),
        description: context.t('قرأت كل شيء. أحسنت!', 'Nothing new to read.'),
      ),
      InboxFilter.requests => UiEmpty(
        icon: Icons.mark_email_read_outlined,
        title: context.t('لا طلبات مراسلة', 'No message requests'),
        description: context.t(
          'عندما يراسلك لاعب لا تتابعه سيظهر طلبه هنا.',
          'When a player you do not follow messages you, it shows up here.',
        ),
      ),
      InboxFilter.groups => UiEmpty(
        icon: Icons.groups_rounded,
        title: context.t('لا مجموعات بعد', 'No group chats yet'),
        description: context.t(
          'انضم إلى فريق أو مباراة وستجد محادثتها هنا.',
          'Join a team or a match and its chat appears here.',
        ),
      ),
      InboxFilter.direct || InboxFilter.all => UiEmpty(
        icon: Icons.chat_bubble_outline_rounded,
        title: context.t('ابدأ أول محادثة', 'Start your first chat'),
        description: context.t(
          'راسل لاعباً لتتفق على مباراة أو تدريب.',
          'Message a player to set up a match or a training.',
        ),
        action: UiButton(
          label: context.t('رسالة جديدة', 'New message'),
          icon: Icons.edit_square,
          variant: UiButtonVariant.gradient,
          onPressed: _startNew,
        ),
      ),
    };
  }
}

/// "Message requests (2)" at the top of the inbox.
class _RequestsRow extends StatelessWidget {
  const _RequestsRow({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiPressable(
      onTap: onTap,
      semanticLabel: context.t('طلبات المراسلة', 'Message requests'),
      builder: (BuildContext context, Set<WidgetState> s) => Container(
        color: s.contains(WidgetState.hovered) ? p.accent.withValues(alpha: 0.6) : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: <Widget>[
            const UiIconBox(Icons.mark_email_unread_outlined, size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(context.t('طلبات المراسلة', 'Message requests'), style: context.tLabel),
                  const SizedBox(height: 3),
                  Text(
                    context.t('من لاعبين لا تتابعهم', 'From players you do not follow'),
                    style: context.tMutedSm,
                  ),
                ],
              ),
            ),
            UnreadBadge(count: count),
          ],
        ),
      ),
    );
  }
}

class _NoChatSelected extends StatelessWidget {
  const _NoChatSelected({required this.onNew});

  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const BrandMark(size: 72),
            const SizedBox(height: 18),
            Text(context.t('رسائلك', 'Your messages'), style: context.tTitle),
            const SizedBox(height: 6),
            Text(
              context.t(
                'اختر محادثة من القائمة أو ابدأ واحدة جديدة.',
                'Pick a conversation from the list or start a new one.',
              ),
              style: context.tMuted,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            UiButton(
              label: context.t('رسالة جديدة', 'New message'),
              icon: Icons.edit_square,
              variant: UiButtonVariant.gradient,
              onPressed: onNew,
            ),
          ],
        ),
      ),
    );
  }
}

class _GuestMessages extends StatelessWidget {
  const _GuestMessages({required this.onSignIn});

  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: UiAppBar(title: context.t('الرسائل', 'Messages'), automaticallyImplyLeading: false),
      body: UiEmpty(
        icon: Icons.chat_bubble_outline_rounded,
        title: context.t('سجّل الدخول لتراسل اللاعبين', 'Sign in to message players'),
        description: context.t(
          'تواصل مع فريقك واتفق على المباريات من مكان واحد.',
          'Talk to your team and set up matches in one place.',
        ),
        action: UiButton(
          label: context.t('تسجيل الدخول أو إنشاء حساب', 'Sign in or create an account'),
          variant: UiButtonVariant.gradient,
          onPressed: onSignIn,
        ),
      ),
    );
  }
}
