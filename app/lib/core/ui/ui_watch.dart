import 'package:ajdabiya_play/core/theme/material.dart';

/// Rebuilds when any of the [on] listenables changes:
/// `Watch(on: <Listenable>[app.social, app.chat], builder: (context) => …)`.
class Watch extends StatelessWidget {
  const Watch({super.key, required this.on, required this.builder});

  final List<Listenable> on;
  final Widget Function(BuildContext context) builder;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(on),
      builder: (BuildContext context, Widget? _) => builder(context),
    );
  }
}
