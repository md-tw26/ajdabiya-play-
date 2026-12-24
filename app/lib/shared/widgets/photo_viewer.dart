import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/media_file.dart';
import 'package:ajdabiya_play/shared/widgets/media_view.dart';
import 'package:ajdabiya_play/shared/widgets/remote_image.dart';

/// Opens a picture full screen: pinch to zoom, the cross to go back.
Future<void> openPhoto(BuildContext context, {MediaFile? file, int art = 0, String caption = ''}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (BuildContext context) => PhotoViewer(file: file, art: art, caption: caption),
    ),
  );
}

/// Full-screen photo: pinch to zoom, tap the close button to go back.
class PhotoViewer extends StatelessWidget {
  const PhotoViewer({super.key, this.file, this.art = 0, required this.caption});

  final MediaFile? file;
  final int art;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Center(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: file == null
                  ? AspectRatio(aspectRatio: 1.25, child: MediaPicture(art: art))
                  : RemoteImage(file!.url, fit: BoxFit.contain),
            ),
          ),
          PositionedDirectional(
            top: 0,
            start: 4,
            child: SafeArea(
              child: UiIconButton(
                icon: Icons.close_rounded,
                tooltip: context.t('إغلاق', 'Close'),
                iconColor: const Color(0xFFFFFFFF),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
          if (caption.trim().isNotEmpty)
            PositionedDirectional(
              start: 0,
              end: 0,
              bottom: 0,
              child: SafeArea(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[Color(0x00000000), Color(0xCC000000)],
                    ),
                  ),
                  child: Text(
                    caption,
                    style: context.tBody.copyWith(color: const Color(0xFFFFFFFF)),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
