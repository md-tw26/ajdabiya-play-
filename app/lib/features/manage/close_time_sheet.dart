import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/input_formatters.dart';
import 'package:ajdabiya_play/data/logic/booking_rules.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter, TextInputFormatter;

/// Takes an hour off the market: someone booked by phone, or the pitch is
/// closed for maintenance.
Future<void> showCloseTimeSheet(BuildContext context, Venue venue, DateTime start) {
  return showUiSheet<void>(
    context,
    title: '${context.fmtDay(start)} · ${context.fmtClock(start)}',
    builder: (BuildContext ctx) => _CloseForm(venue: venue, start: start),
  );
}

class _CloseForm extends StatefulWidget {
  const _CloseForm({required this.venue, required this.start});

  final Venue venue;
  final DateTime start;

  @override
  State<_CloseForm> createState() => _CloseFormState();
}

class _CloseFormState extends State<_CloseForm> {
  static const List<int> _lengths = <int>[60, 90, 120, 180, 240];

  final TextEditingController _name = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _note = TextEditingController();
  late final TextEditingController _price = TextEditingController(
    text: '${priceFor(widget.venue.pricePerHour, 60)}',
  );
  bool _booking = true;
  int _minutes = 60;
  bool _priceEdited = false;
  bool _busy = false;
  String? _nameProblem;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _note.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_booking && _name.text.trim().isEmpty) {
      setState(() => _nameProblem = context.t('اكتب اسم من حجز', 'Write who booked'));
      return;
    }
    final String done = _booking
        ? context.t('سُجّل الحجز', 'Booking written in')
        : context.t('أُغلق الموعد', 'Time closed');
    setState(() => _busy = true);
    final Outcome<void> r = await context.app.pitches.closeTime(
      widget.venue.id,
      start: widget.start,
      minutes: _minutes,
      note: _note.text,
      guestName: _booking ? _name.text : '',
      guestPhone: _booking ? _phone.text : '',
      total: _booking ? int.tryParse(_price.text) ?? 0 : 0,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (!showFailure(context, r)) {
      Navigator.of(context).pop();
      UiToast.success(done);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UiTabs(
          index: _booking ? 0 : 1,
          onChanged: (int i) => setState(() => _booking = i == 0),
          tabs: <UiTabItem>[
            UiTabItem(label: context.t('حجز هاتفي', 'Phone booking'), icon: Icons.call_outlined),
            UiTabItem(label: context.t('إغلاق', 'Close'), icon: Icons.lock_outline_rounded),
          ],
        ),
        const SizedBox(height: 16),
        Text(context.t('المدة', 'Length'), style: context.tLabel),
        const SizedBox(height: 8),
        UiChipRow<int>(
          values: _lengths,
          selected: _minutes,
          labelOf: (int m) => context.fmtDuration(m),
          onSelected: (int m) => setState(() {
            _minutes = m;
            if (!_priceEdited) {
              _price.text = '${priceFor(widget.venue.pricePerHour, m)}';
            }
          }),
          padding: EdgeInsets.zero,
        ),
        if (_booking) ...<Widget>[
          const SizedBox(height: 16),
          UiTextField(
            controller: _name,
            label: context.t('اسم من حجز', 'Who booked'),
            leading: const Icon(Icons.person_outline_rounded),
            maxLength: 60,
            errorText: _nameProblem,
            onChanged: (_) {
              if (_nameProblem != null) {
                setState(() => _nameProblem = null);
              }
            },
          ),
          const SizedBox(height: 12),
          UiTextField(
            controller: _phone,
            label: context.t('هاتفه (اختياري)', 'Their phone (optional)'),
            leading: const Icon(Icons.call_outlined),
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            maxLength: 20,
            inputFormatters: const <TextInputFormatter>[WesternDigitsFormatter()],
          ),
          const SizedBox(height: 12),
          UiTextField(
            controller: _price,
            label: context.t('المبلغ (د.ل)', 'Amount (LYD)'),
            leading: const Icon(Icons.payments_outlined),
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            maxLength: 5,
            inputFormatters: <TextInputFormatter>[
              const WesternDigitsFormatter(),
              FilteringTextInputFormatter.digitsOnly,
            ],
            onChanged: (_) => _priceEdited = true,
          ),
        ],
        const SizedBox(height: 12),
        UiTextField(
          controller: _note,
          label: _booking
              ? context.t('ملاحظة (اختياري)', 'Note (optional)')
              : context.t('السبب (اختياري)', 'Reason (optional)'),
          hint: _booking ? null : context.t('مثال: صيانة الإضاءة', 'e.g. Fixing the lights'),
          maxLength: 140,
        ),
        const SizedBox(height: 18),
        UiButton(
          label: _booking
              ? context.t('سجّل الحجز', 'Write it in')
              : context.t('أغلق الموعد', 'Close this time'),
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _save,
        ),
      ],
    );
  }
}
