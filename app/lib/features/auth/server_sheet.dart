import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/net/address_text.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';

/// Where the server is, for people who run it themselves while developing.
/// Apps built with an address (`--dart-define=API_URL=…`) never show this.
Future<void> showServerSheet(BuildContext context) => showUiSheet<void>(
  context,
  title: context.t('عنوان الخادم', 'Server address'),
  builder: (BuildContext context) => const _ServerForm(),
);

class _ServerForm extends StatefulWidget {
  const _ServerForm();

  @override
  State<_ServerForm> createState() => _ServerFormState();
}

class _ServerFormState extends State<_ServerForm> {
  late final TextEditingController _address = TextEditingController(text: context.app.address.base);
  String? _problem;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  void _save() {
    final String? base = readAddress(_address.text);
    if (base == null) {
      setState(() => _problem = context.t('هذا ليس عنواناً صحيحاً', 'This is not a valid address'));
      return;
    }
    final AppState app = context.app;
    Navigator.of(context).pop();
    unawaited(app.moveTo(base));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          context.t(
            'على هاتف حقيقي اكتب عنوان جهاز الكمبيوتر الذي يعمل عليه الخادم. يجب أن يكون الاثنان على شبكة الواي فاي نفسها.',
            'On a real phone, type the address of the computer that runs the server. Both must be on the same Wi-Fi.',
          ),
          style: context.tMuted,
        ),
        const SizedBox(height: 16),
        UiTextField(
          controller: _address,
          label: context.t('العنوان', 'Address'),
          hint: '192.168.1.5:8000',
          errorText: _problem,
          textDirection: TextDirection.ltr,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.done,
          leading: const Icon(Icons.dns_outlined),
          onSubmitted: (String _) => _save(),
        ),
        const SizedBox(height: 16),
        UiButton(
          label: context.t('اتصال', 'Connect'),
          variant: UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          expand: true,
          onPressed: _save,
        ),
      ],
    );
  }
}
