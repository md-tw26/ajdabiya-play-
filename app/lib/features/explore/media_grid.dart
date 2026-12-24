import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/text_utils.dart';
import 'package:ajdabiya_play/data/models/social_models.dart';
import 'package:ajdabiya_play/shared/widgets/media_view.dart';

/// One square of a photo grid: the picture, a play mark on clips and the
/// like count. Tapping opens the post.
class MediaCell extends StatelessWidget {
  const MediaCell({super.key, required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    const Color white = Color(0xFFFFFFFF);
    const List<Shadow> shadow = <Shadow>[Shadow(color: Color(0x99000000), blurRadius: 6)];
    return UiPressable(
      onTap: () => openPost(context, post.id),
      semanticLabel: post.kind == PostKind.highlight ? context.t('مقطع', 'Clip') : context.t('صورة', 'Photo'),
      builder: (BuildContext context, Set<WidgetState> s) => Stack(
        fit: StackFit.expand,
        children: <Widget>[
          MediaPicture(file: post.media, art: post.mediaVariant, small: true),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Color(0x00000000), Color(0x99000000)],
              ),
            ),
          ),
          if (post.kind == PostKind.highlight)
            const PositionedDirectional(
              top: 6,
              end: 6,
              child: Icon(Icons.play_arrow_rounded, size: 22, color: white, shadows: shadow),
            ),
          PositionedDirectional(
            bottom: 5,
            start: 7,
            child: Row(
              children: <Widget>[
                const Icon(Icons.favorite_rounded, size: 13, color: white, shadows: shadow),
                const SizedBox(width: 3),
                Text(
                  compactCount(post.likes),
                  style: const TextStyle(
                    color: white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    shadows: shadow,
                  ),
                ),
              ],
            ),
          ),
          if (s.contains(WidgetState.hovered)) const ColoredBox(color: Color(0x22FFFFFF)),
        ],
      ),
    );
  }
}
