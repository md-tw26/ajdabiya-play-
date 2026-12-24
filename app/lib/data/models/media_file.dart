/// A picture or a clip somebody uploaded.
class MediaFile {
  const MediaFile({
    required this.id,
    required this.url,
    required this.thumb,
    this.isVideo = false,
    this.width = 0,
    this.height = 0,
    this.seconds = 0,
  });

  final String id;
  final String url;

  /// A small copy for lists. For a clip it is its first picture, or empty.
  final String thumb;
  final bool isVideo;
  final int width;
  final int height;

  /// How long a clip is.
  final int seconds;

  /// Width over height; 4:3 when the size is not known.
  double get ratio => width > 0 && height > 0 ? width / height : 4 / 3;
}
