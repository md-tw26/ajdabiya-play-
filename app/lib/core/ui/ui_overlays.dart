import 'dart:async';
import 'dart:math' as math;

import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui_button.dart';
import 'package:ajdabiya_play/core/ui/ui_tokens.dart';

// ---------------------------------------------------------------- Sheet ----

/// A bottom sheet in shadcn's Drawer style: rounded top, a grab handle, an
/// optional title and description, content that scrolls when it is tall and
/// lifts above the keyboard.
///
/// Pass `scrollable: false` when [builder] returns its own scroll view.
Future<T?> showUiSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  String? title,
  String? description,
  bool scrollable = true,
  bool dismissible = true,
  double maxHeightFactor = 0.92,
  EdgeInsetsGeometry padding = const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 20),
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (BuildContext sheetContext) => _UiSheetFrame(
      title: title,
      description: description,
      scrollable: scrollable,
      maxHeightFactor: maxHeightFactor,
      padding: padding,
      builder: builder,
    ),
  );
}

class _UiSheetFrame extends StatelessWidget {
  const _UiSheetFrame({
    required this.builder,
    required this.scrollable,
    required this.maxHeightFactor,
    required this.padding,
    this.title,
    this.description,
  });

  final WidgetBuilder builder;
  final String? title;
  final String? description;
  final bool scrollable;
  final double maxHeightFactor;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final MediaQueryData media = MediaQuery.of(context);
    final double keyboard = media.viewInsets.bottom;
    final double available = media.size.height - keyboard - media.padding.top;
    final double maxHeight = math.min(media.size.height * maxHeightFactor, math.max(available, 200));

    final Widget content = Builder(builder: builder);
    return AnimatedPadding(
      duration: const Duration(milliseconds: 100),
      padding: EdgeInsets.only(bottom: keyboard),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: p.borderStrong, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            if (title != null)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title!, style: context.tTitle),
                    if (description != null) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(description!, style: context.tMuted),
                    ],
                  ],
                ),
              ),
            Flexible(
              child: scrollable
                  ? SingleChildScrollView(
                      padding: padding.add(EdgeInsets.only(bottom: keyboard > 0 ? 0 : media.padding.bottom)),
                      child: content,
                    )
                  : Padding(
                      padding: padding.add(EdgeInsets.only(bottom: keyboard > 0 ? 0 : media.padding.bottom)),
                      child: content,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------------------- Dialog ----

Future<T?> showUiDialog<T>(BuildContext context, {required WidgetBuilder builder, bool dismissible = true}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierColor: const Color(0x99000000),
    builder: (BuildContext dialogContext) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Builder(builder: builder),
      ),
    ),
  );
}

/// shadcn's AlertDialog: a question and two buttons. Resolves to true when
/// the person confirms.
Future<bool> showUiConfirm(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  required String cancelLabel,
  String? description,
  bool destructive = false,
}) async {
  final bool? result = await showUiDialog<bool>(
    context,
    builder: (BuildContext ctx) => Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(title, style: ctx.tTitle),
          if (description != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(description, style: ctx.tMuted),
          ],
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              UiButton(
                label: cancelLabel,
                variant: UiButtonVariant.outline,
                onPressed: () => Navigator.of(ctx).pop(false),
              ),
              UiButton(
                label: confirmLabel,
                variant: destructive ? UiButtonVariant.destructive : UiButtonVariant.primary,
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  return result ?? false;
}

// ----------------------------------------------------------------- Menu ----

@immutable
class UiMenuItem<T> {
  const UiMenuItem({
    required this.value,
    required this.label,
    this.icon,
    this.destructive = false,
    this.dividerBefore = false,
  });

  final T value;
  final String label;
  final IconData? icon;
  final bool destructive;
  final bool dividerBefore;
}

/// shadcn's DropdownMenu, opened next to the widget that owns [anchor].
Future<T?> showUiMenu<T>(BuildContext anchor, {required List<UiMenuItem<T>> items, double minWidth = 200}) {
  final RenderBox button = anchor.findRenderObject()! as RenderBox;
  final RenderBox overlay = Overlay.of(anchor).context.findRenderObject()! as RenderBox;
  final RelativeRect position = RelativeRect.fromRect(
    Rect.fromPoints(
      button.localToGlobal(Offset.zero, ancestor: overlay),
      button.localToGlobal(button.size.bottomRight(Offset.zero), ancestor: overlay),
    ),
    Offset.zero & overlay.size,
  );
  final AppColors colors = anchor.appColors;

  final List<PopupMenuEntry<T>> entries = <PopupMenuEntry<T>>[];
  for (final UiMenuItem<T> item in items) {
    if (item.dividerBefore) {
      entries.add(const PopupMenuDivider(height: 9));
    }
    final Color ink = item.destructive ? colors.error.color : colors.textPrimary;
    entries.add(
      PopupMenuItem<T>(
        value: item.value,
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: <Widget>[
            if (item.icon != null) ...<Widget>[
              Icon(item.icon, size: 18, color: ink),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: ink),
              ),
            ),
          ],
        ),
      ),
    );
  }

  return showMenu<T>(
    context: anchor,
    position: position,
    items: entries,
    constraints: BoxConstraints(minWidth: minWidth, maxWidth: 300),
  );
}

/// An icon button that opens a [showUiMenu] and reports the choice.
class UiMenuButton<T> extends StatelessWidget {
  const UiMenuButton({
    super.key,
    required this.items,
    required this.onSelected,
    required this.tooltip,
    this.icon = Icons.more_horiz_rounded,
    this.size = UiButtonSize.md,
  });

  final List<UiMenuItem<T>> items;
  final ValueChanged<T> onSelected;
  final String tooltip;
  final IconData icon;
  final UiButtonSize size;

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (BuildContext anchor) => UiIconButton(
        icon: icon,
        tooltip: tooltip,
        size: size,
        onPressed: () async {
          final T? value = await showUiMenu<T>(anchor, items: items);
          if (value != null) {
            onSelected(value);
          }
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- Toast ----

enum UiToastKind { neutral, success, error, warning, info }

/// Sonner-style toasts: a card that drops in from the top and goes away by
/// itself, or when swiped up. They sit above sheets and dialogs.
///
/// Needs `MaterialApp(navigatorKey: UiToast.navigatorKey)`.
abstract final class UiToast {
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  static OverlayEntry? _current;

  static void show(
    String title, {
    String? description,
    UiToastKind kind = UiToastKind.neutral,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(milliseconds: 3600),
  }) {
    final OverlayState? overlay = navigatorKey.currentState?.overlay;
    if (overlay == null) {
      return;
    }
    _current?.remove();
    _current = null;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (BuildContext context) => _ToastView(
        title: title,
        description: description,
        kind: kind,
        actionLabel: actionLabel,
        onAction: onAction,
        duration: duration,
        onDone: () {
          if (entry.mounted) {
            entry.remove();
          }
          if (identical(_current, entry)) {
            _current = null;
          }
        },
      ),
    );
    _current = entry;
    overlay.insert(entry);
  }

  static void success(String title, {String? description}) =>
      show(title, description: description, kind: UiToastKind.success);

  static void error(String title, {String? description}) =>
      show(title, description: description, kind: UiToastKind.error);

  static void info(String title, {String? description}) =>
      show(title, description: description, kind: UiToastKind.info);
}

class _ToastView extends StatefulWidget {
  const _ToastView({
    required this.title,
    required this.kind,
    required this.duration,
    required this.onDone,
    this.description,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? description;
  final UiToastKind kind;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
  final VoidCallback onDone;

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    reverseDuration: const Duration(milliseconds: 180),
  );
  Timer? _timer;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _anim.forward();
    _timer = Timer(widget.duration, _close);
  }

  Future<void> _close() async {
    if (_closing || !mounted) {
      return;
    }
    _closing = true;
    _timer?.cancel();
    await _anim.reverse();
    widget.onDone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final AppColors colors = context.appColors;
    final (IconData?, Color) mark = switch (widget.kind) {
      UiToastKind.success => (Icons.check_circle_rounded, colors.success.color),
      UiToastKind.error => (Icons.error_rounded, colors.error.color),
      UiToastKind.warning => (Icons.warning_rounded, colors.warning.color),
      UiToastKind.info => (Icons.info_rounded, colors.info.color),
      UiToastKind.neutral => (null, p.foreground),
    };

    final Widget card = Material(
      color: UiPalette.transparent,
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 10, 12),
        decoration: BoxDecoration(
          color: p.popover,
          borderRadius: UiRadius.rXl,
          border: Border.all(color: p.borderStrong),
          boxShadow: p.shadowLg,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            if (mark.$1 != null) ...<Widget>[
              Icon(mark.$1, size: 22, color: mark.$2),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(widget.title, style: context.tLabel, maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (widget.description != null)
                    Text(
                      widget.description!,
                      style: context.tMutedSm,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            if (widget.actionLabel != null) ...<Widget>[
              const SizedBox(width: 8),
              UiButton(
                label: widget.actionLabel,
                variant: UiButtonVariant.link,
                onPressed: () {
                  widget.onAction?.call();
                  _close();
                },
              ),
            ],
          ],
        ),
      ),
    );

    return Positioned.fill(
      child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: FadeTransition(
                opacity: _anim,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, -0.4),
                    end: Offset.zero,
                  ).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic)),
                  child: GestureDetector(
                    onVerticalDragEnd: (DragEndDetails d) {
                      if ((d.primaryVelocity ?? 0) < -80) {
                        _close();
                      }
                    },
                    child: card,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
