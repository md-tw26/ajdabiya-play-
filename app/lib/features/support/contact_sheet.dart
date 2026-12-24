import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/validators.dart';
import 'package:ajdabiya_play/data/logic/support_rules.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/state/outcome.dart';

IconData ticketCategoryIcon(String key) => switch (key) {
  'account' => Icons.person_outline_rounded,
  'booking' => Icons.event_available_rounded,
  'payment' => Icons.account_balance_wallet_rounded,
  'match' => Icons.sports_soccer_rounded,
  _ => Icons.help_outline_rounded,
};

/// A message to the team: a topic, a subject and what is wrong.
Future<void> showContactSheet(BuildContext context, {String? category}) {
  return showUiSheet<void>(
    context,
    title: context.t('راسل الفريق', 'Write to the team'),
    description: context.t(
      'ستصلك تحديثات طلبك في الإشعارات.',
      'Updates on your request show up in your notifications.',
    ),
    builder: (BuildContext ctx) => _ContactForm(category: category),
  );
}

class _ContactForm extends StatefulWidget {
  const _ContactForm({this.category});

  final String? category;

  @override
  State<_ContactForm> createState() => _ContactFormState();
}

class _ContactFormState extends State<_ContactForm> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _subject = TextEditingController();
  final TextEditingController _message = TextEditingController();
  late String? _category = widget.category;
  bool _missingCategory = false;
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    final bool fieldsOk = _form.currentState?.validate() ?? false;
    final String? category = _category;
    setState(() => _missingCategory = category == null);
    if (!fieldsOk || category == null) {
      return;
    }
    setState(() => _busy = true);
    final Outcome<SupportTicket> r = await context.app.support.submit(
      subject: _subject.text,
      category: category,
      message: _message.text,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (showFailure(context, r)) {
      return;
    }
    final String number = ltr(r.value!.number);
    final String title = context.t('وصلتنا رسالتك', 'We got your message');
    final String detail = context.t(
      'رقم الطلب $number. سنخبرك بأي تحديث في الإشعارات.',
      'Request $number. We will tell you about any update in your notifications.',
    );
    Navigator.of(context).pop();
    UiToast.success(title, description: detail);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 4),
          UiSelect<String>(
            label: context.t('الموضوع', 'Topic'),
            hint: context.t('اختر الموضوع', 'Choose a topic'),
            sheetTitle: context.t('الموضوع', 'Topic'),
            value: _category,
            errorText: _missingCategory && _category == null
                ? context.fieldMessage(FieldError.required)
                : null,
            options: <UiSelectOption<String>>[
              for (final String k in kTicketCategories)
                UiSelectOption<String>(
                  value: k,
                  label: context.bi(ticketCategoryLabel(k)),
                  icon: ticketCategoryIcon(k),
                ),
            ],
            onChanged: (String v) => setState(() {
              _category = v;
              _missingCategory = false;
            }),
          ),
          const SizedBox(height: 14),
          UiTextFormField(
            controller: _subject,
            label: context.t('العنوان', 'Subject'),
            hint: context.t('عن ماذا تسأل؟', 'What is it about?'),
            maxLength: kSubjectMax,
            textInputAction: TextInputAction.next,
            validator: (String? v) {
              final FieldError? e = validateTicketSubject(v);
              return e == null ? null : context.fieldMessage(e);
            },
          ),
          const SizedBox(height: 14),
          UiTextFormField(
            controller: _message,
            label: context.t('التفاصيل', 'Details'),
            hint: context.t(
              'اشرح ما حدث وما كنت تحاول فعله.',
              'Tell us what happened and what you were trying to do.',
            ),
            minLines: 4,
            maxLines: 7,
            maxLength: kMessageMax,
            showCounter: true,
            validator: (String? v) {
              final FieldError? e = validateTicketMessage(v);
              return e == null ? null : context.fieldMessage(e);
            },
          ),
          const SizedBox(height: 18),
          UiButton(
            label: context.t('إرسال', 'Send'),
            icon: Icons.send_rounded,
            variant: UiButtonVariant.gradient,
            size: UiButtonSize.lg,
            expand: true,
            loading: _busy,
            onPressed: _send,
          ),
        ],
      ),
    );
  }
}
