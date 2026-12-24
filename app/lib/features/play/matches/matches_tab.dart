import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/time_format.dart' show dateOnly;
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/play/matches/create_match_screen.dart';
import 'package:ajdabiya_play/features/play/matches/match_card.dart';
import 'package:ajdabiya_play/features/play/matches/match_widgets.dart';
import 'package:ajdabiya_play/features/play/play_labels.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';

/// Matches to join: filter by kind, size and level, see your own, answer the
/// results that wait for you, or start one.
class MatchesTab extends StatefulWidget {
  const MatchesTab({super.key});

  @override
  State<MatchesTab> createState() => _MatchesTabState();
}

class _MatchesTabState extends State<MatchesTab> {
  int _view = 0;
  MatchKind? _kind;
  bool _needsPlayers = false;
  bool _myLevel = false;
  VenueType? _type;

  bool get _filtered => _kind != null || _needsPlayers || _myLevel || _type != null;

  void _create() {
    if (!requireAccount(
      context,
      reason: context.t('سجّل الدخول لتنشئ مباراة.', 'Sign in to create a match.'),
    )) {
      return;
    }
    pushScreen<void>(context, const CreateMatchScreen());
  }

  void _reset() => setState(() {
    _kind = null;
    _needsPlayers = false;
    _myLevel = false;
    _type = null;
  });

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.matches, app.directory, app.teams, app.auth],
      builder: (BuildContext context) {
        final bool guest = app.auth.isGuest;
        final List<MatchGame> awaiting = guest ? const <MatchGame>[] : app.matches.awaitingMyConfirmation;
        final bool mineView = !guest && _view == 1;
        return LoadGate(
          load: app.matches.listLoad,
          retry: app.matches.loadMatches,
          skeleton: const CardListSkeleton(picture: 0),
          builder: (BuildContext context) => RefreshIndicator(
            onRefresh: app.matches.loadMatches,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: <Widget>[
                for (final MatchGame m in awaiting)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ResultPrompt(match: m),
                  ),
                UiButton(
                  label: context.t('أنشئ مباراة', 'Create a match'),
                  icon: Icons.add_rounded,
                  variant: UiButtonVariant.gradient,
                  size: UiButtonSize.lg,
                  expand: true,
                  onPressed: _create,
                ),
                if (!guest) ...<Widget>[
                  const SizedBox(height: 14),
                  UiTabs(
                    tabs: <UiTabItem>[
                      UiTabItem(label: context.t('اكتشف', 'Discover')),
                      UiTabItem(
                        label: context.t('مبارياتي', 'My matches'),
                        count: app.matches.mineUpcoming.length,
                      ),
                    ],
                    index: _view,
                    onChanged: (int i) => setState(() => _view = i),
                  ),
                ],
                const SizedBox(height: 14),
                if (mineView) ..._mine(context) else ..._discover(context),
              ],
            ),
          ),
        );
      },
    );
  }

  // --------------------------------------------------------------- discover --

  List<Widget> _discover(BuildContext context) {
    final AppState app = context.app;
    final bool guest = app.auth.isGuest;
    final List<MatchGame> list = app.matches.upcoming(
      kind: _kind,
      level: _myLevel && !guest ? app.auth.me.level : null,
      type: _type,
      needsPlayers: _needsPlayers,
    );
    return <Widget>[
      UiChipRow<MatchKind?>(
        values: <MatchKind?>[null, ...MatchKind.values],
        labelOf: (MatchKind? k) => k == null ? context.t('الكل', 'All') : context.bi(matchKindLabel(k)),
        iconOf: (MatchKind? k) => k == null ? null : matchKindIcon(k),
        selected: _kind,
        onSelected: (MatchKind? k) => setState(() => _kind = k),
        padding: EdgeInsets.zero,
      ),
      const SizedBox(height: 10),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: <Widget>[
            UiChip(
              label: context.t('تحتاج لاعبين', 'Needs players'),
              icon: Icons.person_add_alt_1_rounded,
              selected: _needsPlayers,
              onTap: () => setState(() => _needsPlayers = !_needsPlayers),
            ),
            if (!guest) ...<Widget>[
              const SizedBox(width: 8),
              UiChip(
                label: context.t('مستواي', 'My level'),
                icon: Icons.bolt_rounded,
                selected: _myLevel,
                onTap: () => setState(() => _myLevel = !_myLevel),
              ),
            ],
            for (final VenueType t in VenueType.values) ...<Widget>[
              const SizedBox(width: 8),
              UiChip(
                label: t.code,
                selected: _type == t,
                onTap: () => setState(() => _type = _type == t ? null : t),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 14),
      if (list.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: UiEmpty(
            icon: Icons.sports_soccer_rounded,
            title: _filtered
                ? context.t('لا مباريات بهذه المواصفات', 'No matches like that')
                : context.t('لا مباريات قادمة', 'No matches coming up'),
            description: _filtered
                ? context.t(
                    'خفّف التصفية أو أنشئ مباراتك الخاصة.',
                    'Loosen the filters or start your own match.',
                  )
                : context.t('كن أول من ينظّم مباراة اليوم.', 'Be the first to organise one.'),
            action: _filtered
                ? UiButton(
                    label: context.t('إعادة ضبط', 'Reset'),
                    variant: UiButtonVariant.outline,
                    onPressed: _reset,
                  )
                : UiButton(
                    label: context.t('أنشئ مباراة', 'Create a match'),
                    icon: Icons.add_rounded,
                    onPressed: _create,
                  ),
          ),
        )
      else
        ..._byDay(context, list),
    ];
  }

  // ------------------------------------------------------------------- mine --

  List<Widget> _mine(BuildContext context) {
    final AppState app = context.app;
    final List<MatchGame> upcoming = app.matches.mineUpcoming;
    final List<MatchGame> history = app.matches.mineHistory;
    if (upcoming.isEmpty && history.isEmpty) {
      return <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: UiEmpty(
            icon: Icons.event_available_rounded,
            title: context.t('لا مباريات بعد', 'No matches yet'),
            description: context.t(
              'انضم إلى مباراة مفتوحة أو أنشئ مباراتك.',
              'Join an open match or create your own.',
            ),
            action: UiButton(
              label: context.t('اكتشف المباريات', 'Discover matches'),
              onPressed: () => setState(() => _view = 0),
            ),
          ),
        ),
      ];
    }
    return <Widget>[
      if (upcoming.isNotEmpty) ...<Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(context.t('القادمة', 'Upcoming'), style: context.tTitle),
        ),
        for (final MatchGame m in upcoming)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: MatchCard(match: m),
          ),
      ],
      if (history.isNotEmpty) ...<Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 10),
          child: Text(context.t('السابقة', 'Past'), style: context.tTitle),
        ),
        for (final MatchGame m in history)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: MatchCard(match: m),
          ),
      ],
    ];
  }

  /// Cards under a heading for each day. The list is already in time order.
  List<Widget> _byDay(BuildContext context, List<MatchGame> list) {
    final List<Widget> out = <Widget>[
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          context.countOf(
            list.length,
            ar: ('مباراة', 'مباراتان', 'مباريات', 'مباراة'),
            en: ('match', 'matches'),
          ),
          style: context.tMutedSm,
        ),
      ),
    ];
    DateTime? day;
    for (final MatchGame m in list) {
      final DateTime d = dateOnly(m.start);
      if (day != d) {
        day = d;
        out.add(
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 10),
            child: Text(context.fmtDay(d), style: context.tTitle),
          ),
        );
      }
      out.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: MatchCard(match: m),
        ),
      );
    }
    return out;
  }
}
