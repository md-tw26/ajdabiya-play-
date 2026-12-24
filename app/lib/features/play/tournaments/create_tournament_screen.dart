import 'dart:math' as math;

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/logic/play_rules.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/play/tournaments/tournament_screen.dart';
import 'package:ajdabiya_play/features/wallet/top_up_sheet.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// Organise a round-robin: name, how many teams, entry fee and prize, the
/// first day and a pitch. The fixtures are drawn when the last team signs up.
class CreateTournamentScreen extends StatefulWidget {
  const CreateTournamentScreen({super.key});

  @override
  State<CreateTournamentScreen> createState() => _CreateTournamentScreenState();
}

class _CreateTournamentScreenState extends State<CreateTournamentScreen> {
  static const int _nameMin = 3;
  static const int _nameMax = 40;

  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _about = TextEditingController();

  /// Tomorrow and the three weeks after it: nobody starts a tournament today.
  late final List<DateTime> _days = bookableDays(clockNow(), count: 22).skip(1).toList();
  late DateTime _day = _days[6];
  int _teams = 8;
  int _fee = 50;
  int _prize = 1000;
  String _venueId = '';
  bool _busy = false;

  /// The fees may not cover the prize; then the organiser puts the rest in.
  int get _deposit => math.max(0, _prize - _fee * _teams);

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  String? _nameError(String? value) {
    final int n = (value ?? '').trim().runes.length;
    if (n < _nameMin || n > _nameMax) {
      return context.t(
        'الاسم من $_nameMin إلى $_nameMax حرفاً',
        'The name needs $_nameMin to $_nameMax characters',
      );
    }
    return null;
  }

  Future<void> _create() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) {
      return;
    }
    final AppState app = context.app;
    if (!app.wallet.canPay(_deposit)) {
      await showTopUpSheet(context);
      return;
    }
    setState(() => _busy = true);
    final Outcome<Tournament> r = await app.tournaments.create(
      name: _name.text,
      maxTeams: _teams,
      fee: _fee,
      prize: _prize,
      start: _day,
      about: _about.text,
      venueId: _venueId.isEmpty ? null : _venueId,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (showFailure(context, r)) {
      return;
    }
    UiToast.success(
      context.t('أُنشئت البطولة', 'Tournament created'),
      description: context.t('التسجيل مفتوح للفرق الآن.', 'Teams can sign up now.'),
    );
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (BuildContext c) => TournamentScreen(tournamentId: r.value!.id)),
    );
  }

  /// What the organiser pays now, and why.
  Widget _depositNote(BuildContext context) {
    final int deposit = _deposit;
    if (deposit == 0) {
      return Text(
        _prize == 0
            ? context.t(
                'بلا جائزة مالية. الرسوم تصلك في نهاية البطولة.',
                'No cash prize. The fees reach you at the end.',
              )
            : context.t(
                'الرسوم تغطي الجائزة. لا يُخصم منك شيء الآن.',
                'The fees cover the prize. Nothing is taken from you now.',
              ),
        style: context.tMutedSm,
      );
    }
    final bool enough = context.app.wallet.canPay(deposit);
    return UiAlert(
      variant: enough ? UiAlertVariant.info : UiAlertVariant.warning,
      icon: Icons.verified_user_outlined,
      title: context.t(
        'ضمان الجائزة ${context.fmtMoney(deposit)}',
        'Prize deposit ${context.fmtMoney(deposit)}',
      ),
      description: enough
          ? context.t(
              'الرسوم لا تغطي الجائزة كاملة، فيُحجز الفرق من محفظتك. يُردّ إليك إن أُلغيت البطولة.',
              'The fees do not cover the whole prize, so the rest is held from your wallet. It comes back if the tournament is called off.',
            )
          : context.t(
              'رصيدك ${context.fmtMoney(context.app.wallet.balance)} لا يكفي للضمان. اشحن المحفظة، أو قلّل الجائزة، أو زد الرسوم.',
              'Your balance ${context.fmtMoney(context.app.wallet.balance)} does not cover it. Top up, lower the prize or raise the fee.',
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    return Scaffold(
      appBar: UiAppBar(title: context.t('بطولة جديدة', 'New tournament')),
      body: UiMaxWidth(
        maxWidth: 560,
        child: Form(
          key: _form,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: <Widget>[
              UiTextFormField(
                controller: _name,
                label: context.t('اسم البطولة', 'Tournament name'),
                hint: context.t('مثال: كأس الحي', 'e.g. The Neighbourhood Cup'),
                maxLength: _nameMax,
                required: true,
                textInputAction: TextInputAction.next,
                validator: _nameError,
              ),
              const SizedBox(height: 18),
              Text(context.t('عدد الفرق', 'Number of teams'), style: context.tLabel),
              const SizedBox(height: 10),
              UiChipRow<int>(
                values: kTournamentSizes,
                labelOf: (int n) => '$n',
                selected: _teams,
                onSelected: (int n) => setState(() => _teams = n),
                padding: EdgeInsets.zero,
              ),
              const SizedBox(height: 6),
              Text(
                context.t(
                  'كل فريق يلاقي الآخر مرة. تستمر نحو ${_teams - 1} أسابيع بمباراة كل أسبوع.',
                  'Everyone plays everyone once: about ${_teams - 1} weeks, one round a week.',
                ),
                style: context.tMutedSm,
              ),
              const SizedBox(height: 18),
              UiCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(child: Text(context.t('رسوم التسجيل', 'Entry fee'), style: context.tBody)),
                        UiStepper(
                          value: _fee,
                          min: 0,
                          max: 500,
                          step: 10,
                          format: (int v) => v == 0 ? context.t('مجاني', 'Free') : context.fmtMoney(v),
                          decrementLabel: context.t('أنقص', 'Less'),
                          incrementLabel: context.t('أزد', 'More'),
                          onChanged: (int v) => setState(() => _fee = v),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(height: 1, color: p.border),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(context.t('جائزة البطل', 'Winner\'s prize'), style: context.tBody),
                        ),
                        UiStepper(
                          value: _prize,
                          min: 0,
                          max: 20000,
                          step: 100,
                          format: (int v) => v == 0 ? context.t('بلا', 'None') : context.fmtMoney(v),
                          decrementLabel: context.t('أنقص', 'Less'),
                          incrementLabel: context.t('أزد', 'More'),
                          onChanged: (int v) => setState(() => _prize = v),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Watch(on: <Listenable>[app.wallet], builder: _depositNote),
              const SizedBox(height: 18),
              UiSelect<DateTime>(
                value: _day,
                label: context.t('أول يوم', 'First day'),
                sheetTitle: context.t('اختر أول يوم', 'Choose the first day'),
                leadingIcon: Icons.event_rounded,
                options: <UiSelectOption<DateTime>>[
                  for (final DateTime d in _days)
                    UiSelectOption<DateTime>(value: d, label: context.fmtDay(d)),
                ],
                onChanged: (DateTime d) => setState(() => _day = d),
              ),
              const SizedBox(height: 18),
              UiSelect<String>(
                value: _venueId,
                label: context.t('الملعب (اختياري)', 'Pitch (optional)'),
                sheetTitle: context.t('اختر الملعب', 'Choose a pitch'),
                leadingIcon: Icons.stadium_outlined,
                options: <UiSelectOption<String>>[
                  UiSelectOption<String>(value: '', label: context.t('يُحدَّد لاحقاً', 'To be decided')),
                  for (final Venue v in app.directory.venues)
                    UiSelectOption<String>(
                      value: v.id,
                      label: context.bi(v.name),
                      subtitle: '${v.type.code} · ${context.fmtMoney(v.pricePerHour)}',
                    ),
                ],
                onChanged: (String id) => setState(() => _venueId = id),
              ),
              const SizedBox(height: 18),
              UiTextField(
                controller: _about,
                label: context.t('وصف البطولة (اختياري)', 'About the tournament (optional)'),
                hint: context.t(
                  'القواعد، المواعيد، وكل ما يهم الفرق.',
                  'Rules, times and anything teams should know.',
                ),
                minLines: 3,
                maxLines: 6,
                maxLength: 300,
                showCounter: true,
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: UiStickyBar(
        child: Watch(
          on: <Listenable>[app.wallet],
          builder: (BuildContext context) => UiButton(
            label: app.wallet.canPay(_deposit)
                ? context.t('أنشئ البطولة', 'Create tournament')
                : context.t('اشحن المحفظة', 'Top up'),
            icon: app.wallet.canPay(_deposit)
                ? Icons.emoji_events_outlined
                : Icons.account_balance_wallet_outlined,
            variant: UiButtonVariant.gradient,
            size: UiButtonSize.lg,
            expand: true,
            loading: _busy,
            onPressed: _create,
          ),
        ),
      ),
    );
  }
}
