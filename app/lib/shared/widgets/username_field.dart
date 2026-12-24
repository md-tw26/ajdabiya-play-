import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/validators.dart';
import 'package:ajdabiya_play/state/auth_controller.dart';

enum UsernameCheck { idle, checking, ok, taken, invalid }

/// The username box with a live "is it free?" answer. It checks a moment
/// after typing stops, shows a spinner, a tick or a cross, and fails the
/// form's validation when the name is taken.
///
/// Sign-up and Edit profile both use it. Give [initial] the username the
/// person already has: leaving it unchanged needs no check.
class UsernameField extends StatefulWidget {
  const UsernameField({
    super.key,
    required this.controller,
    this.initial = '',
    this.textInputAction = TextInputAction.next,
  });

  final TextEditingController controller;
  final String initial;
  final TextInputAction textInputAction;

  @override
  State<UsernameField> createState() => UsernameFieldState();
}

class UsernameFieldState extends State<UsernameField> {
  Timer? _debounce;
  int _token = 0;
  UsernameCheck _check = UsernameCheck.idle;

  UsernameCheck get check => _check;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  /// For the save button: the server said the name is gone after all.
  void markTaken() {
    if (mounted) {
      setState(() => _check = UsernameCheck.taken);
    }
  }

  bool get _unchanged =>
      widget.initial.isNotEmpty &&
      widget.controller.text.trim().toLowerCase() == widget.initial.toLowerCase();

  void _onChanged(String value) {
    _debounce?.cancel();
    final String u = value.trim();
    if (u.isEmpty || _unchanged) {
      setState(() => _check = UsernameCheck.idle);
      return;
    }
    if (validateUsername(u) != null) {
      setState(() => _check = UsernameCheck.invalid);
      return;
    }
    setState(() => _check = UsernameCheck.checking);
    final AuthController auth = context.app.auth;
    final int token = ++_token;
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      final bool? free = await auth.usernameAvailable(u);
      if (!mounted || token != _token) {
        return;
      }
      setState(
        () => _check = switch (free) {
          true => UsernameCheck.ok,
          false => UsernameCheck.taken,
          null => UsernameCheck.idle, // Not reachable: the save button will tell.
        },
      );
    });
  }

  String? _validate(String? v) {
    final FieldError? e = validateUsername(v);
    if (e != null) {
      return context.fieldMessage(e);
    }
    if (_check == UsernameCheck.taken && !_unchanged) {
      return context.t('اسم المستخدم محجوز، جرّب غيره', 'That username is taken, try another');
    }
    return null;
  }

  Widget? _statusIcon(AppColors c) {
    switch (_check) {
      case UsernameCheck.idle:
        return null;
      case UsernameCheck.checking:
        // Kept out of the accessibility tree: appearing there while someone types
        // makes the browser rebuild the box and lose the text.
        return const ExcludeSemantics(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        );
      case UsernameCheck.ok:
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Icon(Icons.check_circle_rounded, color: c.success.color),
        );
      case UsernameCheck.taken:
      case UsernameCheck.invalid:
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Icon(Icons.cancel_rounded, color: c.error.color),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.appColors;
    return UiTextFormField(
      controller: widget.controller,
      label: context.t('اسم المستخدم', 'Username'),
      hint: 'ahmed_m',
      description: _check == UsernameCheck.ok
          ? context.t('متاح، وهو لك.', 'Available, it is yours.')
          : context.t(
              'حروف لاتينية وأرقام و _ ، يبدأ بحرف.',
              'Letters, numbers and _ , starting with a letter.',
            ),
      leading: const Text('@'),
      trailing: _statusIcon(c),
      textDirection: TextDirection.ltr,
      textInputAction: widget.textInputAction,
      maxLength: 20,
      required: true,
      autofillHints: const <String>[AutofillHints.newUsername],
      validator: _validate,
      onChanged: _onChanged,
    );
  }
}
