import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/state/outcome.dart';

class _Reason {
  const _Reason(this.key, this.ar, this.en, this.icon);

  final String key;
  final String ar;
  final String en;
  final IconData icon;
}

const List<_Reason> _reasons = <_Reason>[
  _Reason('spam', 'رسائل مزعجة أو إعلان', 'Spam or advertising', Icons.campaign_outlined),
  _Reason('abuse', 'إساءة أو تنمّر', 'Abuse or bullying', Icons.report_gmailerrorred_rounded),
  _Reason('fake', 'حساب أو معلومة مضللة', 'Fake account or misleading', Icons.gpp_maybe_outlined),
  _Reason('inappropriate', 'محتوى غير لائق', 'Inappropriate content', Icons.visibility_off_outlined),
  _Reason('other', 'سبب آخر', 'Something else', Icons.more_horiz_rounded),
];

/// "Report this": a reason and optional details. The report goes to the
/// support queue with the target's name, and the person gets a notification
/// when the team starts reviewing it.
Future<void> showReportSheet(
  BuildContext context, {
  required String target,
  required String targetType,
  required String targetId,
}) {
  return showUiSheet<void>(
    context,
    title: context.t('الإبلاغ', 'Report'),
    description: context.t(
      'لماذا تبلّغ عن $target؟ بلاغك سري.',
      'Why are you reporting $target? Your report is private.',
    ),
    builder: (BuildContext ctx) => _ReportBody(target: target, targetType: targetType, targetId: targetId),
  );
}

class _ReportBody extends StatefulWidget {
  const _ReportBody({required this.target, required this.targetType, required this.targetId});

  final String target;
  final String targetType;
  final String targetId;

  @override
  State<_ReportBody> createState() => _ReportBodyState();
}

class _ReportBodyState extends State<_ReportBody> {
  final TextEditingController _details = TextEditingController();
  String? _reason;
  bool _busy = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final _Reason r = _reasons.firstWhere((_Reason x) => x.key == _reason);
    setState(() => _busy = true);
    final Outcome<Object?> sent = await context.app.support.submit(
      subject: context.t('بلاغ عن ${widget.target}', 'Report about ${widget.target}'),
      category: r.key,
      message: _details.text.trim().isEmpty ? r.en : _details.text,
      isReport: true,
      target: widget.target,
      targetType: widget.targetType,
      targetId: widget.targetId,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (showFailure(context, sent)) {
      return;
    }
    Navigator.of(context).pop();
    UiToast.success(
      context.t('وصلنا بلاغك', 'We got your report'),
      description: context.t('سنراجعه ونخبرك بالنتيجة.', 'We will review it and tell you the outcome.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final _Reason r in _reasons)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: UiOptionCard(
              selected: _reason == r.key,
              onTap: () => setState(() => _reason = r.key),
              title: context.t(r.ar, r.en),
              leading: UiIconBox(r.icon, size: 34),
            ),
          ),
        const SizedBox(height: 4),
        UiTextField(
          controller: _details,
          label: context.t('تفاصيل (اختياري)', 'Details (optional)'),
          hint: context.t('ماذا حدث؟', 'What happened?'),
          maxLines: 3,
          minLines: 2,
          maxLength: 300,
        ),
        const SizedBox(height: 16),
        UiButton(
          label: context.t('إرسال البلاغ', 'Send report'),
          variant: UiButtonVariant.destructive,
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _reason == null ? null : _send,
        ),
      ],
    );
  }
}
