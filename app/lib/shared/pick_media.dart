import 'dart:async';
import 'dart:io' show File;

import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/state/app_core.dart' show OutgoingFile;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

/// What the server takes for a clip (settings.MAX_VIDEO_BYTES).
const int _mostClipBytes = 50 * 1024 * 1024;

final ImagePicker _picker = ImagePicker();

/// Lets the person take or choose a photo. It is made smaller on the phone
/// first, to save their data. Null when they changed their mind.
Future<OutgoingFile?> pickPhoto(BuildContext context) async {
  final String refused = _refused(context);
  final ImageSource? source = await _source(context, context.t('إضافة صورة', 'Add a photo'), video: false);
  if (source == null) {
    return null;
  }
  return _guard(refused, () async {
    final XFile? file = await _picker.pickImage(
      source: source,
      maxWidth: 2000,
      maxHeight: 2000,
      imageQuality: 88,
      requestFullMetadata: false,
    );
    return file == null
        ? null
        : OutgoingFile(name: _name(file, 'photo.jpg'), bytes: await file.readAsBytes());
  });
}

/// Several photos at once, for a pitch.
Future<List<OutgoingFile>> pickPhotos(BuildContext context, {required int most}) async {
  final List<OutgoingFile>? out = await _guard(_refused(context), () async {
    final List<XFile> files = await _picker.pickMultiImage(
      maxWidth: 2000,
      maxHeight: 2000,
      imageQuality: 88,
      requestFullMetadata: false,
    );
    return <OutgoingFile>[
      for (final XFile f in files.take(most))
        OutgoingFile(name: _name(f, 'photo.jpg'), bytes: await f.readAsBytes()),
    ];
  });
  return out ?? const <OutgoingFile>[];
}

/// A short clip of a match, a minute at most when it is filmed here.
Future<OutgoingFile?> pickClip(BuildContext context) async {
  final String refused = _refused(context);
  final String tooBig = context.t(
    'المقطع أكبر من 50 ميغابايت. اختر مقطعاً أقصر.',
    'The clip is over 50 MB. Choose a shorter one.',
  );
  final ImageSource? source = await _source(context, context.t('إضافة مقطع', 'Add a clip'), video: true);
  if (source == null) {
    return null;
  }
  return _guard(refused, () async {
    final XFile? file = await _picker.pickVideo(source: source, maxDuration: const Duration(minutes: 1));
    if (file == null) {
      return null;
    }
    if (await file.length() > _mostClipBytes) {
      UiToast.error(tooBig);
      return null;
    }
    return OutgoingFile(
      name: _name(file, 'clip.mp4'),
      bytes: await file.readAsBytes(),
      isVideo: true,
      seconds: await _secondsOf(file),
    );
  });
}

String _name(XFile file, String fallback) => file.name.trim().isEmpty ? fallback : file.name;

/// How long a clip is; 0 when this device cannot say.
Future<int> _secondsOf(XFile file) async {
  final VideoPlayerController player = kIsWeb
      ? VideoPlayerController.networkUrl(Uri.parse(file.path))
      : VideoPlayerController.file(File(file.path));
  try {
    await player.initialize().timeout(const Duration(seconds: 6));
    return player.value.duration.inSeconds;
  } on Object {
    return 0;
  } finally {
    unawaited(player.dispose());
  }
}

/// Camera or gallery. Computers without a camera go straight to the files.
Future<ImageSource?> _source(BuildContext context, String title, {required bool video}) async {
  if (kIsWeb || !_picker.supportsImageSource(ImageSource.camera)) {
    return ImageSource.gallery;
  }
  return showUiSheet<ImageSource>(
    context,
    title: title,
    builder: (BuildContext ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        UiItem(
          leading: UiIconBox(video ? Icons.videocam_outlined : Icons.photo_camera_outlined),
          title: video ? ctx.t('صوّر الآن', 'Film now') : ctx.t('التقط صورة', 'Take a photo'),
          onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
        ),
        UiItem(
          leading: const UiIconBox(Icons.photo_library_outlined),
          title: ctx.t('اختر من المعرض', 'Choose from the gallery'),
          onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
        ),
      ],
    ),
  );
}

String _refused(BuildContext context) => context.t(
  'تعذّر فتح الصور. اسمح للتطبيق بالوصول إليها من إعدادات الهاتف.',
  'Photos could not be opened. Allow access in the phone settings.',
);

/// The phone may refuse (no permission): say so instead of failing silently.
Future<T?> _guard<T>(String refused, Future<T?> Function() pick) async {
  try {
    return await pick();
  } on Object catch (problem) {
    debugPrint('pick media: $problem');
    UiToast.error(refused);
    return null;
  }
}
