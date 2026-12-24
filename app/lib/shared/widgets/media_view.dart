import 'dart:async';

import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/media_file.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/shared/open_link.dart';
import 'package:ajdabiya_play/shared/widgets/media_art.dart';
import 'package:ajdabiya_play/shared/widgets/remote_image.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:video_player/video_player.dart';

/// An uploaded photo, or the drawn picture that stands in for one.
class MediaPicture extends StatelessWidget {
  const MediaPicture({super.key, this.file, this.art = 0, this.small = false});

  final MediaFile? file;
  final int art;

  /// The small copy is enough: lists, tiles and quotes.
  final bool small;

  @override
  Widget build(BuildContext context) {
    final MediaFile? f = file;
    final String address = f == null ? '' : (small || f.isVideo ? f.thumb : f.url);
    return address.isEmpty ? MediaArt(variant: art) : RemoteImage(address);
  }
}

/// A pitch's first photo, or its drawn picture.
class PitchPicture extends StatelessWidget {
  const PitchPicture(this.venue, {super.key, this.small = true});

  final Venue? venue;
  final bool small;

  @override
  Widget build(BuildContext context) =>
      MediaPicture(file: venue?.photos.firstOrNull, art: venue?.imageVariant ?? 1, small: small);
}

/// A clip that plays where it stands. Nothing is downloaded before the person
/// presses play.
class ClipPlayer extends StatefulWidget {
  const ClipPlayer({super.key, required this.file, this.art = 0});

  final MediaFile file;
  final int art;

  /// Windows and Linux have no built-in player; the clip opens outside.
  static bool get _supported =>
      kIsWeb ||
      <TargetPlatform>{
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      }.contains(defaultTargetPlatform);

  @override
  State<ClipPlayer> createState() => _ClipPlayerState();
}

class _ClipPlayerState extends State<ClipPlayer> {
  VideoPlayerController? _player;
  bool _loading = false;
  bool _failed = false;

  @override
  void dispose() {
    unawaited(_player?.dispose());
    super.dispose();
  }

  Future<void> _toggle() async {
    final VideoPlayerController? player = _player;
    if (player != null) {
      await (player.value.isPlaying ? player.pause() : player.play());
      return;
    }
    if (!ClipPlayer._supported) {
      await openLink(context, Uri.parse(widget.file.url));
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
    });
    final VideoPlayerController fresh = VideoPlayerController.networkUrl(Uri.parse(widget.file.url));
    try {
      await fresh.initialize();
      if (!mounted) {
        await fresh.dispose();
        return;
      }
      setState(() {
        _player = fresh;
        _loading = false;
      });
      await fresh.play();
    } on Object {
      await fresh.dispose();
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  static String _clock(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Widget _badge(String text) => PositionedDirectional(
    end: 10,
    bottom: 12,
    child: DecoratedBox(
      decoration: const BoxDecoration(color: Color(0xB3000000), borderRadius: UiRadius.rSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          ltr(text),
          style: context.tSmall.copyWith(color: const Color(0xFFFFFFFF), fontWeight: FontWeight.w600),
        ),
      ),
    ),
  );

  Widget _button(IconData icon) => Center(
    child: Container(
      width: 64,
      height: 64,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x99000000)),
      child: Icon(icon, size: 38, color: const Color(0xFFFFFFFF)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final VideoPlayerController? player = _player;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _loading ? null : () => unawaited(_toggle()),
      child: ColoredBox(
        color: const Color(0xFF000000),
        child: player == null
            ? Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  MediaPicture(file: widget.file, art: widget.art),
                  if (_loading)
                    const Center(child: CircularProgressIndicator(color: Color(0xFFFFFFFF)))
                  else
                    _button(_failed ? Icons.refresh_rounded : Icons.play_arrow_rounded),
                  if (_failed)
                    Align(
                      alignment: const Alignment(0, 0.62),
                      child: UiBadge(
                        context.t('تعذّر تشغيل المقطع', 'The clip did not play'),
                        variant: UiBadgeVariant.destructive,
                      ),
                    ),
                  if (widget.file.seconds > 0) _badge(_clock(Duration(seconds: widget.file.seconds))),
                ],
              )
            : ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: player,
                builder: (BuildContext context, VideoPlayerValue v, Widget? _) => Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    FittedBox(
                      child: SizedBox(width: v.size.width, height: v.size.height, child: VideoPlayer(player)),
                    ),
                    if (!v.isPlaying && !v.isBuffering)
                      _button(v.isCompleted ? Icons.replay_rounded : Icons.play_arrow_rounded),
                    if (v.isBuffering)
                      const Center(child: CircularProgressIndicator(color: Color(0xFFFFFFFF))),
                    _badge(_clock(v.duration - v.position)),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: UiProgress(
                        value: v.duration.inMilliseconds == 0
                            ? 0
                            : v.position.inMilliseconds / v.duration.inMilliseconds,
                        height: 4,
                        gradient: true,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
