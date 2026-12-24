import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';

/// A picture from the server. While it loads the box pulses; when it cannot
/// be loaded [fallback] takes its place.
class RemoteImage extends StatelessWidget {
  const RemoteImage(this.url, {super.key, this.fit = BoxFit.cover, this.fallback, this.semanticLabel});

  final String url;
  final BoxFit fit;
  final Widget? fallback;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Image.network(
      url,
      fit: fit,
      semanticLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
      gaplessPlayback: true,
      width: double.infinity,
      height: double.infinity,
      frameBuilder: (BuildContext context, Widget child, int? frame, bool wasLoaded) =>
          wasLoaded || frame != null
          ? child
          : fallback ?? const UiSkeleton(width: double.infinity, height: double.infinity, radius: 0),
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
          fallback ??
          ColoredBox(
            color: p.muted,
            child: Center(child: Icon(Icons.image_not_supported_outlined, color: p.mutedForeground)),
          ),
    );
  }
}
