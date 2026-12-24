import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/logic/support_rules.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:ajdabiya_play/features/settings/info_pages.dart' show kSupportEmail;
import 'package:ajdabiya_play/features/support/contact_sheet.dart';
import 'package:ajdabiya_play/features/support/faq_content.dart';
import 'package:ajdabiya_play/features/support/ticket_sheet.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

/// How many requests to list before "show all".
const int _kTicketsShown = 4;

/// Help and support: search the answers, chat with the team, write to it,
/// and follow the requests you already sent.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  final TextEditingController _search = TextEditingController();
  final Set<String> _open = <String>{};
  String _query = '';
  bool _allTickets = false;
  bool _opening = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggle(String id) => setState(() {
    if (!_open.remove(id)) {
      _open.add(id);
    }
  });

  void _clearSearch() {
    _search.clear();
    setState(() => _query = '');
  }

  void _write() {
    if (!requireAccount(
      context,
      reason: context.t('سجّل الدخول لتراسل الفريق.', 'Sign in to write to the team.'),
    )) {
      return;
    }
    showContactSheet(context);
  }

  Future<void> _chat() async {
    if (_opening ||
        !requireAccount(
          context,
          reason: context.t('سجّل الدخول لتتحدث مع الفريق.', 'Sign in to chat with the team.'),
        )) {
      return;
    }
    _opening = true;
    final Outcome<ChatThread> r = await context.app.chat.openSupport();
    _opening = false;
    if (mounted && !showFailure(context, r)) {
      openChat(context, r.value!.id);
    }
  }

  Future<void> _copyEmail() async {
    final String done = context.t('تم نسخ البريد', 'Email copied');
    await Clipboard.setData(const ClipboardData(text: kSupportEmail));
    UiToast.success(done);
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Scaffold(
      appBar: UiAppBar(title: context.t('المساعدة والدعم', 'Help and support')),
      body: LoadOnce(
        load: app.support.loadTickets,
        child: Watch(
          on: <Listenable>[app.support, app.auth],
          builder: (BuildContext context) {
            final bool searching = _query.trim().isNotEmpty;
            return UiMaxWidth(
              maxWidth: 640,
              child: ListView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: <Widget>[
                  UiSearchField(
                    controller: _search,
                    hint: context.t('ابحث في الأسئلة الشائعة', 'Search the help centre'),
                    onChanged: (String v) => setState(() => _query = v),
                    onClear: _clearSearch,
                  ),
                  if (searching)
                    ..._results(context)
                  else ...<Widget>[
                    const SizedBox(height: 16),
                    _contact(context),
                    ..._tickets(context, app),
                    ..._topics(context),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- search --

  List<Widget> _results(BuildContext context) {
    final List<FaqItem> found = searchFaq(kFaq, _query, arabic: context.isArabic);
    if (found.isEmpty) {
      return <Widget>[
        const SizedBox(height: 24),
        UiEmpty(
          icon: Icons.search_rounded,
          title: context.t('لم نجد إجابة', 'No answer found'),
          description: context.t(
            'جرّب كلمات أخرى، أو اكتب لنا وسنساعدك.',
            'Try other words, or write to us and we will help.',
          ),
          action: UiButton(
            label: context.t('راسل الفريق', 'Write to the team'),
            icon: Icons.mail_outline_rounded,
            onPressed: _write,
          ),
        ),
      ];
    }
    return <Widget>[
      UiSectionHeader(
        title: context.countOf(
          found.length,
          ar: ('نتيجة', 'نتيجتان', 'نتائج', 'نتيجة'),
          en: ('result', 'results'),
        ),
        padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
      ),
      UiGroup(
        children: <Widget>[
          for (final FaqItem item in found)
            _FaqTile(item: item, open: _open.contains(item.id), onToggle: () => _toggle(item.id)),
        ],
      ),
    ];
  }

  // --------------------------------------------------------------- contact --

  Widget _contact(BuildContext context) {
    final UiPalette p = context.ui;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _ActionCard(
                  icon: Icons.forum_rounded,
                  title: context.t('تحدث مع الفريق', 'Chat with the team'),
                  subtitle: context.t('داخل التطبيق', 'Inside the app'),
                  onTap: _chat,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ActionCard(
                  icon: Icons.mail_outline_rounded,
                  title: context.t('أرسل رسالة', 'Send a message'),
                  subtitle: context.t('نتابع طلبك', 'We follow it up'),
                  onTap: _write,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        UiGroup(
          children: <Widget>[
            UiItem(
              leading: Icon(Icons.alternate_email_rounded, size: 20, color: p.mutedForeground),
              title: context.t('البريد الإلكتروني', 'Email'),
              subtitle: kSupportEmail,
              trailing: Icon(Icons.content_copy_rounded, size: 18, color: p.mutedForeground),
              onTap: _copyEmail,
            ),
          ],
        ),
      ],
    );
  }

  // --------------------------------------------------------------- tickets --

  List<Widget> _tickets(BuildContext context, AppState app) {
    final List<SupportTicket> all = app.auth.isGuest ? const <SupportTicket>[] : app.support.tickets;
    if (all.isEmpty) {
      return const <Widget>[];
    }
    final List<SupportTicket> shown = _allTickets ? all : all.take(_kTicketsShown).toList();
    return <Widget>[
      UiSectionHeader(
        title: context.t('طلباتك', 'Your requests'),
        padding: const EdgeInsets.fromLTRB(2, 24, 2, 10),
      ),
      UiGroup(
        children: <Widget>[
          for (final SupportTicket t in shown)
            UiItem(
              leading: UiIconBox(t.isReport ? Icons.flag_rounded : ticketCategoryIcon(t.category), size: 36),
              title: t.subject,
              subtitle: '${ltr(t.number)} · ${context.fmtAgo(t.at)}',
              trailing: UiBadge(
                context.bi(ticketStatusLabel(t.status)),
                variant: ticketStatusVariant(t.status),
                dense: true,
              ),
              onTap: () => showTicketSheet(context, t.id),
            ),
        ],
      ),
      if (all.length > _kTicketsShown)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: UiButton(
            label: _allTickets
                ? context.t('عرض أقل', 'Show less')
                : context.t('عرض الكل (${all.length})', 'Show all (${all.length})'),
            variant: UiButtonVariant.ghost,
            size: UiButtonSize.sm,
            onPressed: () => setState(() => _allTickets = !_allTickets),
          ),
        ),
    ];
  }

  // ---------------------------------------------------------------- topics --

  List<Widget> _topics(BuildContext context) {
    return <Widget>[
      for (final FaqTopic topic in kFaq) ...<Widget>[
        UiSectionHeader(title: context.bi(topic.title), padding: const EdgeInsets.fromLTRB(2, 24, 2, 10)),
        UiGroup(
          children: <Widget>[
            for (final FaqItem item in topic.items)
              _FaqTile(item: item, open: _open.contains(item.id), onToggle: () => _toggle(item.id)),
          ],
        ),
      ],
    ];
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return UiCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          UiIconBox(icon, size: 38),
          const SizedBox(height: 12),
          Text(title, style: context.tLabel, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(subtitle, style: context.tMutedSm, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

/// A question that opens to show its answer.
class _FaqTile extends StatelessWidget {
  const _FaqTile({required this.item, required this.open, required this.onToggle});

  final FaqItem item;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final String question = context.bi(item.q);
    return Semantics(
      expanded: open,
      child: UiPressable(
        onTap: onToggle,
        semanticLabel: question,
        builder: (BuildContext context, Set<WidgetState> s) => Container(
          color: s.contains(WidgetState.hovered) ? p.accent.withValues(alpha: 0.5) : null,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: Text(question, style: context.tLabel)),
                  const SizedBox(width: 10),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: UiMotion.base,
                    curve: UiMotion.curve,
                    child: Icon(Icons.expand_more_rounded, size: 22, color: p.mutedForeground),
                  ),
                ],
              ),
              AnimatedSize(
                duration: UiMotion.base,
                curve: UiMotion.curve,
                alignment: Alignment.topCenter,
                child: open
                    ? Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: SizedBox(
                          width: double.infinity,
                          child: Text(
                            context.bi(item.a),
                            style: context.tBody.copyWith(color: p.mutedForeground, height: 1.6),
                          ),
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
