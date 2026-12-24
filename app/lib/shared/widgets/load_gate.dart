import 'dart:async';

import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/state/app_core.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// Shows [builder] once something has arrived, [skeleton] while waiting for
/// the first answer, and a way to try again when it did not come.
///
/// What was read before stays on the screen while it is read again.
class LoadGate extends StatelessWidget {
  const LoadGate({
    super.key,
    required this.load,
    required this.retry,
    required this.builder,
    this.skeleton = const ListSkeleton(),
  });

  final Load load;
  final Future<void> Function() retry;
  final WidgetBuilder builder;
  final Widget skeleton;

  @override
  Widget build(BuildContext context) {
    if (load.ready) {
      return builder(context);
    }
    final ApiFailure? failure = load.failure;
    return failure == null ? skeleton : FailureView(failure: failure, retry: retry);
  }
}

/// "Could not reach the server", with a button.
class FailureView extends StatefulWidget {
  const FailureView({super.key, required this.failure, required this.retry, this.extra});

  final ApiFailure failure;
  final Future<void> Function() retry;

  /// Another way out, under the button.
  final Widget? extra;

  @override
  State<FailureView> createState() => _FailureViewState();
}

class _FailureViewState extends State<FailureView> {
  bool _busy = false;

  Future<void> _again() async {
    setState(() => _busy = true);
    await widget.retry();
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool offline = widget.failure.unreachable;
    return UiEmpty(
      icon: offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
      title: offline
          ? context.t('لا يوجد اتصال', 'No connection')
          : context.t('تعذّر التحميل', 'Could not load'),
      description: failureText(context, widget.failure),
      action: Column(
        children: <Widget>[
          UiButton(
            label: context.t('أعد المحاولة', 'Try again'),
            icon: Icons.refresh_rounded,
            variant: UiButtonVariant.outline,
            loading: _busy,
            onPressed: () => unawaited(_again()),
          ),
          if (widget.extra != null) ...<Widget>[const SizedBox(height: 8), widget.extra!],
        ],
      ),
    );
  }
}

/// Rows of a list that is on its way.
class ListSkeleton extends StatelessWidget {
  const ListSkeleton({
    super.key,
    this.rows = 6,
    this.square = false,
    this.padding = const EdgeInsets.all(16),
  });

  final int rows;

  /// Rounded squares (teams, pitches) instead of circles (people).
  final bool square;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: Padding(
        padding: padding,
        child: Column(
          children: <Widget>[
            for (int i = 0; i < rows; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Row(
                  children: <Widget>[
                    if (square)
                      const UiSkeleton(width: 44, height: 44, radius: 12)
                    else
                      const UiSkeleton(height: 44, circle: true),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          UiSkeleton(width: 120 + (i % 3) * 30),
                          const SizedBox(height: 8),
                          UiSkeleton(width: 190 - (i % 2) * 40, height: 11),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Cards with a picture (pitches, tournaments, matches) that are on their way.
class CardListSkeleton extends StatelessWidget {
  const CardListSkeleton({super.key, this.cards = 3, this.picture = 150});

  final int cards;

  /// Height of the picture; 0 for cards without one.
  final double picture;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < cards; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: UiCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (picture > 0) ...<Widget>[
                      UiSkeleton(height: picture, radius: 10),
                      const SizedBox(height: 14),
                    ],
                    UiSkeleton(width: 170 - i * 20, height: 18),
                    const SizedBox(height: 10),
                    const UiSkeleton(width: 220, height: 12),
                    const SizedBox(height: 10),
                    const UiSkeleton(width: 120, height: 12),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Calls [load] once when it appears: a screen that needs something from the
/// server wraps its content in it.
class LoadOnce extends StatefulWidget {
  const LoadOnce({super.key, required this.load, required this.child});

  final Future<void> Function() load;
  final Widget child;

  @override
  State<LoadOnce> createState() => _LoadOnceState();
}

class _LoadOnceState extends State<LoadOnce> {
  @override
  void initState() {
    super.initState();
    // After the first frame, so the answer never lands in the middle of one.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(widget.load());
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The end of a list that has more pages: asks for the next one when it
/// scrolls into view.
class NextPage extends StatelessWidget {
  const NextPage({super.key, required this.list, required this.more});

  final Paged<Object?> list;
  final Future<void> Function() more;

  @override
  Widget build(BuildContext context) {
    if (!list.hasMore) {
      return const SizedBox.shrink();
    }
    // A new key for each page, so it asks again when the list has grown.
    return LoadOnce(
      key: ValueKey<String>(list.next!),
      load: more,
      child: const Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      ),
    );
  }
}

/// The body of a screen about one thing (a post, a match, a team). What is
/// already known shows at once and is read again in the background; what is
/// not shows a skeleton first.
class RemoteItem<T extends Object> extends StatefulWidget {
  const RemoteItem({
    super.key,
    required this.on,
    required this.find,
    required this.load,
    required this.builder,
    required this.gone,
    this.skeleton = const ListSkeleton(),
  });

  final List<Listenable> on;

  /// What the app knows about it now, or null.
  final T? Function() find;
  final Future<Outcome<Object?>> Function() load;
  final Widget Function(BuildContext context, T item) builder;

  /// It was deleted, or never existed.
  final WidgetBuilder gone;
  final Widget skeleton;

  @override
  State<RemoteItem<T>> createState() => _RemoteItemState<T>();
}

class _RemoteItemState<T extends Object> extends State<RemoteItem<T>> {
  bool _asked = false;
  ApiFailure? _failure;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_load()));
  }

  Future<void> _load() async {
    if (!mounted) {
      return;
    }
    final Outcome<Object?> r = await widget.load();
    if (mounted) {
      setState(() {
        _asked = true;
        _failure = r.failure;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Watch(
    on: widget.on,
    builder: (BuildContext context) {
      final T? item = widget.find();
      final bool deleted = _failure?.code == 'not_found';
      if (item != null && !deleted) {
        return widget.builder(context, item);
      }
      if (deleted || (_asked && _failure == null)) {
        return widget.gone(context);
      }
      return _failure == null ? widget.skeleton : FailureView(failure: _failure!, retry: _load);
    },
  );
}
