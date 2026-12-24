import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/logic/booking_rules.dart';
import 'package:ajdabiya_play/data/logic/play_rules.dart';
import 'package:ajdabiya_play/data/models/payment_models.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/features/play/booking/pay_method_picker.dart';
import 'package:ajdabiya_play/features/play/booking/slot_picker.dart';
import 'package:ajdabiya_play/features/play/matches/match_screen.dart';
import 'package:ajdabiya_play/features/play/play_labels.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/open_link.dart';
import 'package:ajdabiya_play/shared/widgets/card_form.dart';
import 'package:ajdabiya_play/state/match_controller.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// Organise a match: choose the kind, the pitch and the hour, how many
/// players and at what level, and pay for the pitch. With [bookingId] the
/// match is built around a booking the person already made.
class CreateMatchScreen extends StatefulWidget {
  const CreateMatchScreen({super.key, this.venueId, this.bookingId});

  final String? venueId;
  final String? bookingId;

  @override
  State<CreateMatchScreen> createState() => _CreateMatchScreenState();
}

class _CreateMatchScreenState extends State<CreateMatchScreen> {
  static const int _minPlayers = 4;

  final GlobalKey<CardFormState> _card = GlobalKey<CardFormState>();
  final TextEditingController _note = TextEditingController();

  late String _venueId = _initialVenueId();
  late int _players = _venue?.type.players ?? 10;
  late PlayerLevel _level = context.app.auth.isGuest ? PlayerLevel.intermediate : context.app.auth.me.level;
  MatchKind _kind = MatchKind.open;
  SlotChoice? _slot;
  PayMethod? _method;
  ApiFailure? _failure;
  bool _busy = false;

  String _initialVenueId() {
    final AppState app = context.app;
    final Booking? b = widget.bookingId == null ? null : app.booking.byId(widget.bookingId!);
    return b?.venueId ?? widget.venueId ?? app.directory.venues.firstOrNull?.id ?? '';
  }

  Booking? get _booking {
    final String? id = widget.bookingId;
    return id == null ? null : context.app.booking.byId(id);
  }

  Venue? get _venue => context.app.directory.venue(_venueId);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  /// What the pitch costs for what is chosen: the booking's price when one
  /// exists, otherwise the price of the chosen hours.
  int _total(Venue venue) {
    final Booking? b = _booking;
    if (b != null) {
      return b.total;
    }
    final SlotChoice? s = _slot;
    return s == null ? 0 : priceFor(venue.pricePerHour, s.minutes);
  }

  PayMethod _methodFor(AppState app, int total) {
    final PayMethod? chosen = _method;
    if (chosen == null || (chosen == PayMethod.wallet && !app.wallet.canPay(total))) {
      return defaultPayMethod(app, total);
    }
    return chosen;
  }

  Future<void> _create(Venue venue) async {
    if (_busy) {
      return;
    }
    final AppState app = context.app;
    final Booking? existing = _booking;
    final SlotChoice? slot = _slot;
    if (existing == null && slot == null) {
      return;
    }
    final int total = _total(venue);
    final PayMethod method = _methodFor(app, total);
    CardDetails? card;
    if (existing == null && method == PayMethod.card) {
      final (bool ready, CardDetails? typed) = readCard(context, _card);
      if (!ready) {
        return;
      }
      card = typed;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _failure = null;
    });
    final NavigatorState nav = Navigator.of(context);
    final String done = context.t('تم إنشاء المباراة', 'Match created');
    final String doneNote = context.t(
      'شاركها مع اللاعبين ليملؤوا المقاعد.',
      'Share it so players fill the seats.',
    );
    final Outcome<MatchGame> r = await app.matches.create(
      NewMatch(
        kind: _kind,
        venueId: venue.id,
        start: existing?.start ?? slot!.start,
        minutes: existing?.minutes ?? slot!.minutes,
        playersNeeded: _players,
        level: _level,
        note: _note.text,
        method: method,
        card: card,
        existingBookingId: existing?.id,
      ),
      openPage: (Uri page) => openLink(context, page),
    );
    if (!mounted) {
      return;
    }
    if (r.ok) {
      UiToast.success(done, description: doneNote);
      await nav.pushReplacement(
        MaterialPageRoute<void>(builder: (BuildContext context) => MatchScreen(matchId: r.value!.id)),
      );
      return;
    }
    setState(() {
      _busy = false;
      _failure = r.failure;
      if (r.code == 'slot_taken') {
        _slot = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final Venue? venue = _venue;
    if (venue == null) {
      return Scaffold(
        appBar: UiAppBar(title: context.t('مباراة جديدة', 'New match')),
        body: UiEmpty(
          icon: Icons.stadium_outlined,
          title: context.t('لا ملاعب متاحة الآن', 'No pitches available right now'),
          description: context.t('جرّب بعد قليل.', 'Try again in a little while.'),
        ),
      );
    }
    final Booking? fixed = _booking;
    final int total = _total(venue);
    final int each = costPerPlayer(total, _players);
    final PayMethod method = _methodFor(app, total);
    final bool ready = fixed != null || _slot != null;
    final int maxPlayers = venue.type.players;
    return Scaffold(
      appBar: UiAppBar(title: context.t('مباراة جديدة', 'New match')),
      body: UiMaxWidth(
        maxWidth: 640,
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            Text(context.t('نوع المباراة', 'Kind'), style: context.tLabel),
            const SizedBox(height: 10),
            UiOptionCard(
              selected: _kind == MatchKind.open,
              onTap: () => setState(() => _kind = MatchKind.open),
              title: context.bi(matchKindLabel(MatchKind.open)),
              subtitle: context.t('يمكن لأي لاعب الانضمام إليها', 'Any player can join'),
              leading: Icon(matchKindIcon(MatchKind.open), size: 22),
            ),
            const SizedBox(height: 8),
            UiOptionCard(
              selected: _kind == MatchKind.friendly,
              onTap: () => setState(() => _kind = MatchKind.friendly),
              title: context.bi(matchKindLabel(MatchKind.friendly)),
              subtitle: context.t('لعب ودّي بين الأصدقاء والمعارف', 'A friendly game between mates'),
              leading: Icon(matchKindIcon(MatchKind.friendly), size: 22),
            ),
            const SizedBox(height: 22),
            Text(context.t('الملعب والموعد', 'Pitch and time'), style: context.tLabel),
            const SizedBox(height: 10),
            if (fixed != null)
              _FixedBooking(venue: venue, booking: fixed)
            else ...<Widget>[
              UiSelect<String>(
                value: _venueId,
                sheetTitle: context.t('اختر الملعب', 'Choose a pitch'),
                leadingIcon: Icons.stadium_outlined,
                options: <UiSelectOption<String>>[
                  for (final Venue v in app.directory.venues)
                    UiSelectOption<String>(
                      value: v.id,
                      label: context.bi(v.name),
                      subtitle:
                          '${v.type.code} · ${context.fmtMoney(v.pricePerHour)} ${context.t('للساعة', 'per hour')}',
                    ),
                ],
                onChanged: (String id) => setState(() {
                  _venueId = id;
                  _slot = null;
                  _players = app.directory.venue(id)?.type.players ?? 10;
                }),
              ),
              const SizedBox(height: 16),
              SlotPicker(
                key: ValueKey<String>(venue.id),
                venue: venue,
                initial: _slot,
                onChanged: (SlotChoice? c) => setState(() => _slot = c),
              ),
            ],
            const SizedBox(height: 22),
            Text(context.t('اللاعبون', 'Players'), style: context.tLabel),
            const SizedBox(height: 10),
            UiCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(context.t('عدد اللاعبين الكلي', 'Total players'), style: context.tBody),
                            Text(
                              context.t(
                                'يشملك أنت. الملعب ${venue.type.code}.',
                                'Including you. The pitch is ${venue.type.code}.',
                              ),
                              style: context.tMutedSm,
                            ),
                          ],
                        ),
                      ),
                      UiStepper(
                        value: _players,
                        min: _minPlayers,
                        max: maxPlayers,
                        decrementLabel: context.t('أنقص', 'Fewer'),
                        incrementLabel: context.t('أزد', 'More'),
                        onChanged: (int v) => setState(() => _players = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Divider(height: 1, color: p.border),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(context.t('حصة كل لاعب', 'Each player pays'), style: context.tBody),
                      ),
                      Text(
                        ready ? context.fmtMoney(each) : '—',
                        style: context.tTitle.copyWith(color: p.primaryInk, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text(context.t('المستوى المطلوب', 'Level'), style: context.tLabel),
            const SizedBox(height: 10),
            UiChipRow<PlayerLevel>(
              values: PlayerLevel.values,
              labelOf: (PlayerLevel l) => context.bi(l.label),
              selected: _level,
              onSelected: (PlayerLevel l) => setState(() => _level = l),
              padding: EdgeInsets.zero,
            ),
            const SizedBox(height: 22),
            UiTextField(
              controller: _note,
              label: context.t('ملاحظة للاعبين (اختياري)', 'Note for players (optional)'),
              hint: context.t(
                'مثال: نحتاج حارس مرمى، بروح رياضية.',
                'e.g. We need a goalkeeper. Good spirit only.',
              ),
              minLines: 2,
              maxLines: 4,
              maxLength: 140,
              showCounter: true,
            ),
            if (fixed == null) ...<Widget>[
              const SizedBox(height: 22),
              Text(context.t('الدفع للملعب', 'Pay for the pitch'), style: context.tLabel),
              const SizedBox(height: 10),
              PayMethodPicker(
                method: method,
                total: total,
                cardKey: _card,
                onChanged: (PayMethod m) => setState(() => _method = m),
                onCardSubmitted: () => _create(venue),
              ),
              const SizedBox(height: 12),
              UiAlert(
                icon: Icons.info_outline_rounded,
                title: context.t('تحجز الملعب أنت', 'You book the pitch'),
                description: context.t(
                  'يدفع اللاعبون حصتهم لك عند اللقاء. تُحجز الساعة باسمك فور إنشاء المباراة.',
                  'Players pay you their share when you meet. The hour is booked in your name as soon as the match is created.',
                ),
              ),
            ],
            if (_failure != null) ...<Widget>[
              const SizedBox(height: 14),
              UiAlert(
                variant: UiAlertVariant.destructive,
                icon: Icons.error_outline_rounded,
                title: context.t('لم تُنشأ المباراة', 'Match not created'),
                description: failureText(context, _failure!),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: UiStickyBar(
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    fixed != null ? context.t('حجزك', 'Your booking') : context.t('الملعب', 'Pitch'),
                    style: context.tMutedSm,
                  ),
                  Text(
                    ready ? context.fmtMoney(total) : context.t('اختر موعداً', 'Pick a time'),
                    style: context.tTitle.copyWith(fontWeight: FontWeight.w800),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            UiButton(
              label: fixed != null || method == PayMethod.cash
                  ? context.t('أنشئ المباراة', 'Create match')
                  : context.t('ادفع وأنشئ', 'Pay and create'),
              icon: Icons.sports_soccer_rounded,
              variant: UiButtonVariant.gradient,
              size: UiButtonSize.lg,
              loading: _busy,
              onPressed: ready ? () => _create(venue) : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// The booking a match is being built around.
class _FixedBooking extends StatelessWidget {
  const _FixedBooking({required this.venue, required this.booking});

  final Venue venue;
  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const UiIconBox(Icons.event_available_rounded, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.bi(venue.name),
                      style: context.tTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${context.fmtDay(booking.start)} · ${context.fmtClock(booking.start)} · ${context.fmtDuration(booking.minutes)}',
                      style: context.tMutedSm,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Icon(Icons.check_circle_outline_rounded, size: 16, color: p.mutedForeground),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.t(
                    'الحجز مؤكد. لن يُخصم شيء آخر.',
                    'This booking is confirmed. Nothing more is charged.',
                  ),
                  style: context.tMutedSm,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
