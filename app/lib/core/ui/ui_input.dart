import 'dart:math' as math;

import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui_tokens.dart';
import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, LengthLimitingTextInputFormatter, SystemChannels, TextInputFormatter;

/// The fields here draw their own box. Without this the theme's border would
/// show up a second time, around the text.
const InputDecoration _bare = InputDecoration(
  isCollapsed: true,
  filled: false,
  contentPadding: EdgeInsets.zero,
  border: InputBorder.none,
  enabledBorder: InputBorder.none,
  focusedBorder: InputBorder.none,
  disabledBorder: InputBorder.none,
  errorBorder: InputBorder.none,
  focusedErrorBorder: InputBorder.none,
);

/// shadcn's Field: a label above, the control, then either a description or
/// the error message below.
class UiField extends StatelessWidget {
  const UiField({
    super.key,
    required this.child,
    this.label,
    this.trailingLabel,
    this.description,
    this.errorText,
    this.required = false,
    this.childSaysLabel = false,
  });

  final Widget child;
  final String? label;

  /// The control tells a screen reader its own label, so the text above it is
  /// not read a second time.
  final bool childSaysLabel;

  /// Sits opposite the label: "Forgot password?" on the password field.
  final Widget? trailingLabel;
  final String? description;
  final String? errorText;
  final bool required;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final bool hasError = errorText != null && errorText!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (label != null || trailingLabel != null) ...<Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: ExcludeSemantics(
                  excluding: childSaysLabel,
                  child: Text.rich(
                    TextSpan(
                      text: label ?? '',
                      style: context.tLabel,
                      children: <InlineSpan>[
                        if (required)
                          TextSpan(
                            text: ' *',
                            style: TextStyle(color: p.destructive),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              ?trailingLabel,
            ],
          ),
          const SizedBox(height: 8),
        ],
        child,
        AnimatedSize(
          duration: UiMotion.fast,
          curve: UiMotion.curve,
          alignment: Alignment.topCenter,
          child: hasError
              ? Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(Icons.error_outline_rounded, size: 15, color: p.destructive),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          errorText!,
                          style: context.tSmall.copyWith(color: p.destructive, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                )
              : (description != null
                    ? Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(description!, style: context.tMutedSm),
                      )
                    : const SizedBox(width: double.infinity)),
        ),
      ],
    );
  }
}

/// A shadcn input: 1px boundary, 10px corners, a purple focus border with a
/// soft halo, and a red one for errors.
class UiTextField extends StatefulWidget {
  const UiTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.label,
    this.hint,
    this.description,
    this.errorText,
    this.leading,
    this.trailing,
    this.obscureText = false,
    this.isPassword = false,
    this.keyboardType,
    this.textInputAction,
    this.textDirection,
    this.textAlign = TextAlign.start,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.showCounter = false,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.autofillHints,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.capitalization = TextCapitalization.none,
    this.required = false,
    this.trailingLabel,
    this.fontSize = 15,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? label;
  final String? hint;
  final String? description;
  final String? errorText;

  /// An icon or a short text at the start, inside the box.
  final Widget? leading;

  /// A button or text at the end, inside the box.
  final Widget? trailing;
  final bool obscureText;

  /// Adds the show/hide eye at the end and starts obscured.
  final bool isPassword;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextDirection? textDirection;
  final TextAlign textAlign;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;
  final bool showCounter;
  final bool enabled;
  final bool readOnly;
  final bool autofocus;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final TextCapitalization capitalization;
  final bool required;
  final Widget? trailingLabel;
  final double fontSize;

  @override
  State<UiTextField> createState() => _UiTextFieldState();
}

class _UiTextFieldState extends State<UiTextField> {
  late FocusNode _focus;
  late TextEditingController _controller;
  bool _ownsFocus = false;
  bool _ownsController = false;
  bool _obscured = true;

  @override
  void initState() {
    super.initState();
    _bindFocus();
    _bindController();
  }

  void _bindFocus() {
    _ownsFocus = widget.focusNode == null;
    _focus = widget.focusNode ?? FocusNode();
    _focus.addListener(_refresh);
  }

  void _bindController() {
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? TextEditingController();
    if (widget.showCounter) {
      _controller.addListener(_refresh);
    }
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(UiTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      _focus.removeListener(_refresh);
      if (_ownsFocus) {
        _focus.dispose();
      }
      _bindFocus();
    }
    if (oldWidget.controller != widget.controller) {
      _controller.removeListener(_refresh);
      if (_ownsController) {
        _controller.dispose();
      }
      _bindController();
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_refresh);
    _controller.removeListener(_refresh);
    if (_ownsFocus) {
      _focus.dispose();
    }
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  /// A tap inside the box but beside the text field itself: on the icon, or in
  /// the empty room under a short text. It means the field all the same.
  void _enter() {
    widget.onTap?.call();
    if (widget.readOnly) {
      return;
    }
    if (_focus.hasFocus) {
      // The keyboard was put away with "back": bring it up again.
      SystemChannels.textInput.invokeMethod<void>('TextInput.show');
    } else {
      _focus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final bool hasError = widget.errorText != null && widget.errorText!.isNotEmpty;
    final bool focused = _focus.hasFocus && widget.enabled;
    final bool multiline = widget.maxLines != 1;
    // A box that starts at one line and grows (a chat message) opens as a
    // normal field, not as a page to fill.
    final bool tall = multiline && widget.minLines != 1;
    final bool obscure = widget.isPassword ? _obscured : widget.obscureText;
    final Color boundary = hasError ? p.destructive : (focused ? p.ring : p.input);

    final TextStyle style = context.tBodyLg.copyWith(
      fontSize: widget.fontSize,
      height: 1.4,
      color: p.foreground,
    );

    final Widget? eye = widget.isPassword
        ? _EyeToggle(obscured: _obscured, onPressed: () => setState(() => _obscured = !_obscured))
        : null;
    final Widget? trailing = widget.trailing ?? eye;

    final Widget input = TextField(
      controller: _controller,
      focusNode: _focus,
      obscureText: obscure,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      textDirection: widget.textDirection,
      textAlign: widget.textAlign,
      maxLines: obscure ? 1 : widget.maxLines,
      minLines: widget.minLines,
      maxLength: widget.maxLength,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      autofocus: widget.autofocus,
      autofillHints: widget.autofillHints,
      inputFormatters: widget.inputFormatters,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      onTap: widget.onTap,
      textCapitalization: widget.capitalization,
      style: style,
      cursorColor: p.primaryInk,
      cursorHeight: widget.fontSize * 1.3,
      buildCounter: (
        BuildContext context, {
        required int currentLength,
        required bool isFocused,
        required int? maxLength,
      }) => null,
      decoration: _bare.copyWith(
        // The room around the text belongs to the field, so that it takes taps.
        contentPadding: EdgeInsetsDirectional.fromSTEB(
          widget.leading != null ? 10 : 14,
          11,
          trailing != null ? 4 : 14,
          11,
        ),
        hintText: widget.hint,
        hintTextDirection: widget.textDirection,
        hintStyle: style.copyWith(color: context.appColorsMuted),
      ),
    );

    final Widget box = AnimatedContainer(
      duration: UiMotion.fast,
      curve: UiMotion.curve,
      constraints: BoxConstraints(minHeight: tall ? 88 : 46),
      padding: EdgeInsetsDirectional.only(
        start: widget.leading != null ? 12 : 0,
        end: trailing != null ? 4 : 0,
      ),
      decoration: BoxDecoration(
        color: widget.enabled ? p.solid(p.dark ? const Color(0x0AFFFFFF) : p.background) : p.muted,
        borderRadius: UiRadius.rLg,
        border: Border.all(color: boundary),
        boxShadow: focused ? p.focusRing(hasError ? p.destructive : p.ring) : p.shadowXs,
      ),
      child: Row(
        crossAxisAlignment: multiline ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: <Widget>[
          if (widget.leading != null) ...<Widget>[
            Padding(
              padding: EdgeInsets.only(top: multiline ? 13 : 0),
              child: IconTheme.merge(
                data: IconThemeData(size: 19, color: p.mutedForeground),
                child: DefaultTextStyle.merge(
                  style: style.copyWith(color: p.mutedForeground),
                  child: widget.leading!,
                ),
              ),
            ),
          ],
          Expanded(
            child: Semantics(label: widget.label, child: input),
          ),
          if (trailing != null)
            IconTheme.merge(
              data: IconThemeData(size: 19, color: p.mutedForeground),
              child: trailing,
            ),
        ],
      ),
    );

    final Widget framed = Opacity(
      opacity: widget.enabled ? 1 : 0.6,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: widget.enabled ? _enter : null,
        child: box,
      ),
    );

    return UiField(
      label: widget.label,
      trailingLabel: widget.trailingLabel,
      description: widget.description,
      errorText: widget.errorText,
      required: widget.required,
      childSaysLabel: true,
      child: widget.showCounter && widget.maxLength != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                framed,
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${_controller.text.characters.length}/${widget.maxLength}',
                    style: context.tMutedSm,
                  ),
                ),
              ],
            )
          : framed,
    );
  }
}

extension on BuildContext {
  Color get appColorsMuted => ui.mutedForeground.withValues(alpha: 0.75);
}

class _EyeToggle extends StatelessWidget {
  const _EyeToggle({required this.obscured, required this.onPressed});

  final bool obscured;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: obscured ? (context.isArabic ? 'إظهار' : 'Show') : (context.isArabic ? 'إخفاء' : 'Hide'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 19),
        ),
      ),
    );
  }
}

/// A [UiTextField] that takes part in a [Form]: `validator` runs on
/// `formKey.currentState!.validate()` and its message shows under the field.
class UiTextFormField extends FormField<String> {
  UiTextFormField({
    super.key,
    TextEditingController? controller,
    FormFieldValidator<String>? validator,
    super.autovalidateMode = AutovalidateMode.disabled,
    String? label,
    String? hint,
    String? description,
    Widget? leading,
    Widget? trailing,
    bool isPassword = false,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    TextDirection? textDirection,
    int? maxLines = 1,
    int? minLines,
    int? maxLength,
    bool showCounter = false,
    super.enabled = true,
    bool autofocus = false,
    bool required = false,
    Iterable<String>? autofillHints,
    List<TextInputFormatter>? inputFormatters,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onSubmitted,
    FocusNode? focusNode,
    Widget? trailingLabel,
    TextCapitalization capitalization = TextCapitalization.none,
  }) : super(
         initialValue: controller?.text ?? '',
         // The controller is the truth: programmatic edits (a demo account
         // filled in) never reach FormField's own value.
         validator: validator == null ? null : (String? value) => validator(controller?.text ?? value),
         builder: (FormFieldState<String> state) {
           return UiTextField(
             controller: controller,
             focusNode: focusNode,
             label: label,
             hint: hint,
             description: description,
             errorText: state.errorText,
             leading: leading,
             trailing: trailing,
             isPassword: isPassword,
             keyboardType: keyboardType,
             textInputAction: textInputAction,
             textDirection: textDirection,
             maxLines: maxLines,
             minLines: minLines,
             maxLength: maxLength,
             showCounter: showCounter,
             enabled: enabled,
             autofocus: autofocus,
             required: required,
             autofillHints: autofillHints,
             inputFormatters: inputFormatters,
             trailingLabel: trailingLabel,
             capitalization: capitalization,
             onChanged: (String value) {
               state.didChange(value);
               onChanged?.call(value);
             },
             onSubmitted: onSubmitted,
           );
         },
       );
}

/// The six-slot one-time code input (shadcn InputOTP).
///
/// One invisible text field holds the digits so the keyboard, paste and SMS
/// autofill all work; the slots only draw them.
class UiOtpInput extends StatefulWidget {
  const UiOtpInput({
    super.key,
    this.length = 6,
    this.controller,
    this.onChanged,
    this.onCompleted,
    this.errorText,
    this.autofocus = true,
    this.enabled = true,
  });

  final int length;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onCompleted;
  final String? errorText;
  final bool autofocus;
  final bool enabled;

  @override
  State<UiOtpInput> createState() => _UiOtpInputState();
}

class _UiOtpInputState extends State<UiOtpInput> {
  late final TextEditingController _controller = widget.controller ?? TextEditingController();
  final FocusNode _focus = FocusNode();
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onText);
  }

  void _onText() {
    final String text = _controller.text;
    widget.onChanged?.call(text);
    if (text.length == widget.length && !_completed) {
      _completed = true;
      widget.onCompleted?.call(text);
    } else if (text.length < widget.length) {
      _completed = false;
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onText);
    if (widget.controller == null) {
      _controller.dispose();
    }
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final bool hasError = widget.errorText != null && widget.errorText!.isNotEmpty;

    return UiField(
      errorText: widget.errorText,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          height: 56,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: TextField(
                  controller: _controller,
                  focusNode: _focus,
                  enabled: widget.enabled,
                  autofocus: widget.autofocus,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  autofillHints: const <String>[AutofillHints.oneTimeCode],
                  enableSuggestions: false,
                  autocorrect: false,
                  showCursor: false,
                  enableInteractiveSelection: false,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(widget.length),
                  ],
                  style: const TextStyle(color: Color(0x00000000), fontSize: 1),
                  cursorColor: const Color(0x00000000),
                  buildCounter: (
                    BuildContext context, {
                    required int currentLength,
                    required bool isFocused,
                    required int? maxLength,
                  }) => null,
                  decoration: _bare,
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: ListenableBuilder(
                    listenable: Listenable.merge(<Listenable>[_controller, _focus]),
                    builder: (BuildContext context, Widget? child) {
                      final String text = _controller.text;
                      final int active = math.min(text.length, widget.length - 1);
                      return Row(
                        children: <Widget>[
                          for (int i = 0; i < widget.length; i++) ...<Widget>[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(
                              child: _OtpSlot(
                                char: i < text.length ? text[i] : '',
                                active: _focus.hasFocus && i == active,
                                error: hasError,
                                palette: p,
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OtpSlot extends StatelessWidget {
  const _OtpSlot({required this.char, required this.active, required this.error, required this.palette});

  final String char;
  final bool active;
  final bool error;
  final UiPalette palette;

  @override
  Widget build(BuildContext context) {
    final Color boundary = error ? palette.destructive : (active ? palette.ring : palette.input);
    return AnimatedContainer(
      duration: UiMotion.fast,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.solid(palette.dark ? const Color(0x0AFFFFFF) : palette.background),
        borderRadius: UiRadius.rLg,
        border: Border.all(color: boundary),
        boxShadow: active ? palette.focusRing(error ? palette.destructive : palette.ring) : palette.shadowXs,
      ),
      child: Text(char, style: context.tH3.copyWith(fontWeight: FontWeight.w700, height: 1.2)),
    );
  }
}

/// A search box: magnifier at the start, a clear button once there is text.
class UiSearchField extends StatelessWidget {
  const UiSearchField({
    super.key,
    this.controller,
    this.focusNode,
    this.hint,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.autofocus = false,
    this.readOnly = false,
    this.trailing,
    this.onClear,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final bool autofocus;
  final bool readOnly;
  final Widget? trailing;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final TextEditingController? c = controller;
    if (c == null) {
      return _build(context, false);
    }
    return ListenableBuilder(
      listenable: c,
      builder: (BuildContext context, Widget? child) => _build(context, c.text.isNotEmpty),
    );
  }

  Widget _build(BuildContext context, bool hasText) {
    final UiPalette p = context.ui;
    return UiTextField(
      controller: controller,
      focusNode: focusNode,
      hint: hint,
      autofocus: autofocus,
      readOnly: readOnly,
      onTap: onTap,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: TextInputAction.search,
      leading: const Icon(Icons.search_rounded),
      trailing: hasText
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                controller?.clear();
                onChanged?.call('');
                onClear?.call();
              },
              child: SizedBox(
                width: 40,
                height: 40,
                child: Icon(Icons.close_rounded, size: 18, color: p.mutedForeground),
              ),
            )
          : trailing,
    );
  }
}
