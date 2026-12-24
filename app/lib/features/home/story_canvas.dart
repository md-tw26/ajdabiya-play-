import 'dart:typed_data';

import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/data/models/media_file.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/shared/widgets/media_art.dart';
import 'package:ajdabiya_play/shared/widgets/remote_image.dart';

/// How many colour backgrounds a text story can use.
const int kStoryLooks = 6;

class _Look {
  const _Look(this.colors, this.ink);

  final List<Color> colors;
  final Color ink;
}

const Color _white = Color(0xFFFFFFFF);
const Color _black = Color(0xFF000000);

// White ink only where it holds contrast; the warm ones get black.
const List<_Look> _looks = <_Look>[
  _Look(<Color>[Color(0xFF833AB4), Color(0xFFC13584)], _white),
  _Look(<Color>[Color(0xFFC13584), Color(0xFFE1306C)], _white),
  _Look(<Color>[Color(0xFFFD1D1D), Color(0xFFF77737)], _black),
  _Look(<Color>[Color(0xFF405DE6), Color(0xFF833AB4)], _white),
  _Look(<Color>[Color(0xFFF77737), Color(0xFFFCAF45)], _black),
  _Look(<Color>[Color(0xFF1C1C1C), Color(0xFF833AB4)], _white),
];

/// The background gradient of a text story look, for the picker swatches.
LinearGradient storyLookGradient(int variant) => LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: _looks[variant % kStoryLooks].colors,
);

/// What one story looks like, edge to edge: a picture, a coloured text card
/// or a score card. Used by the viewer and by the preview when you add one.
class StoryCanvas extends StatelessWidget {
  const StoryCanvas({super.key, required this.item, this.compact = false, this.local});

  final StoryItem item;

  /// A photo that is still on the phone, for the preview.
  final Uint8List? local;

  /// A small preview: smaller type.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final String caption = item.caption ?? '';
    switch (item.kind) {
      case StoryKind.pitch || StoryKind.photo:
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (local != null)
              Image.memory(local!, fit: BoxFit.cover)
            else if (item.media case final MediaFile photo)
              // The whole photo, on a dark ground: phones differ in shape.
              ColoredBox(
                color: _black,
                child: RemoteImage(photo.url, fit: BoxFit.contain),
              )
            else
              MediaArt(variant: item.variant),
            const DecoratedBox(decoration: BoxDecoration(gradient: AppGradients.scrimBottom)),
            if (caption.isNotEmpty)
              Align(
                alignment: const Alignment(0, 0.62),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 28),
                  child: Text(
                    caption,
                    textAlign: TextAlign.center,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _white,
                      fontSize: compact ? 12 : 22,
                      fontWeight: FontWeight.w800,
                      height: 1.35,
                      shadows: const <Shadow>[Shadow(color: Color(0x99000000), blurRadius: 12)],
                    ),
                  ),
                ),
              ),
          ],
        );
      case StoryKind.gradient:
        final _Look look = _looks[item.variant % kStoryLooks];
        return DecoratedBox(
          decoration: BoxDecoration(gradient: storyLookGradient(item.variant)),
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 32),
              child: Text(
                caption,
                textAlign: TextAlign.center,
                maxLines: 8,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: look.ink,
                  fontSize: compact ? 14 : 30,
                  fontWeight: FontWeight.w900,
                  height: 1.3,
                ),
              ),
            ),
          ),
        );
      case StoryKind.score:
        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Color(0xFF1C1C1C), Color(0xFF000000)],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Opacity(opacity: 0.35, child: MediaArt(variant: 1)),
              Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 8 : 14,
                          vertical: compact ? 2 : 5,
                        ),
                        decoration: BoxDecoration(
                          gradient: AppGradients.energy,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          'FULL TIME',
                          style: TextStyle(
                            color: _black,
                            fontSize: compact ? 9 : 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      SizedBox(height: compact ? 8 : 20),
                      Text(
                        item.scoreLine ?? '',
                        textAlign: TextAlign.center,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _white,
                          fontSize: compact ? 15 : 30,
                          fontWeight: FontWeight.w900,
                          height: 1.4,
                        ),
                      ),
                      if (caption.isNotEmpty) ...<Widget>[
                        SizedBox(height: compact ? 6 : 16),
                        Text(
                          caption,
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: const Color(0xFFD9D9D9),
                            fontSize: compact ? 11 : 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
    }
  }
}
