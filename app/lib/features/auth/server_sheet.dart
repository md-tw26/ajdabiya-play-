import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/net/address_text.dart';
import 'package:ajdabiya_play/core/net/find_server.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';

/// Where the server is: on a computer nearby, or on the internet.
/// Apps built with an address (`app/live_server.txt`) never show this.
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
  late final TextEditingController _address = TextEditingController(
    text: context.app.address.guessed ? '' : context.app.address.base,
  );
  String? _problem;
  bool _looking = false;
  bool _notFound = false;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    setState(() {
      _looking = true;
      _notFound = false;
    });
    final String? base = await findServer();
    if (!mounted) {
      return;
    }
    if (base != null) {
      _connect(base);
      return;
    }
    setState(() {
      _looking = false;
      _notFound = true;
    });
  }

  void _save() {
    final String? base = readAddress(_address.text);
    if (base == null) {
      setState(() => _problem = context.t('هذا ليس عنواناً صحيحاً', 'This is not a valid address'));
      return;
    }
    _connect(base);
  }

  void _connect(String base) {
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
            'إن كان الخادم على حاسوبك، فشغّل start_server واجعل الهاتف على شبكة الواي فاي نفسها.',
            'If the server is on your computer, run start_server and keep the phone on the same Wi-Fi.',
          ),
          style: context.tMuted,
        ),
        const SizedBox(height: 16),
        if (canFindServer) ...<Widget>[
          UiButton(
            label: _looking
                ? context.t('أبحث في الشبكة…', 'Looking…')
                : context.t('ابحث عنه في هذه الشبكة', 'Find it on this network'),
            icon: Icons.search_rounded,
            variant: UiButtonVariant.gradient,
            size: UiButtonSize.lg,
            expand: true,
            loading: _looking,
            onPressed: () => unawaited(_find()),
          ),
          if (_notFound) ...<Widget>[
            const SizedBox(height: 12),
            UiAlert(
              variant: UiAlertVariant.warning,
              icon: Icons.search_off_rounded,
              title: context.t('لم أجده على هذه الشبكة', 'It is not on this network'),
              description: context.t(
                'تأكد أن نافذة start_server مفتوحة على الحاسوب، وأن الهاتف على الواي فاي لا على بيانات الجوال، وأن Windows سمح لبرنامج Python بالشبكة الخاصة.',
                'Check that the start_server window is open on the computer, that the phone uses Wi-Fi and not mobile data, and that Windows allowed Python on private networks.',
              ),
            ),
          ],
          const SizedBox(height: 20),
        ],
        UiTextField(
          controller: _address,
          label: context.t('أو اكتب عنوانه', 'Or type its address'),
          description: context.t(
            'كما يظهر في نافذة start_server، أو عنوانه على الإنترنت.',
            'As the start_server window shows it, or its address on the internet.',
          ),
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
          variant: canFindServer ? UiButtonVariant.outline : UiButtonVariant.gradient,
          size: UiButtonSize.lg,
          expand: true,
          onPressed: _looking ? null : _save,
        ),
      ],
    );
  }
}
