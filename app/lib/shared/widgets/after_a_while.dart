import 'dart:async';

import 'package:flutter/widgets.dart';

/// Shows [child] only after this has been on the screen for a while, so that a
/// quick answer never flashes a "please wait".
class AfterAWhile extends StatefulWidget {
  const AfterAWhile({required this.child, this.wait = const Duration(seconds: 5), super.key});

  final Duration wait;
  final Widget child;

  @override
  State<AfterAWhile> createState() => _AfterAWhileState();
}

class _AfterAWhileState extends State<AfterAWhile> {
  late final Timer _timer;
  bool _show = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.wait, () => setState(() => _show = true));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _show ? widget.child : const SizedBox.shrink();
}
