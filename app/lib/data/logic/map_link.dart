/// The place in what a person pasted from a map: "30.7554, 20.2263", or an
/// address that carries it ("…/@30.7554,20.2263,17z", "…?q=30.7554,20.2263").
/// Null when there is none. Short links (maps.app.goo.gl) hold no numbers.
(double, double)? mapPoint(String text) {
  final RegExpMatch? m = RegExp(
    r'(-?\d{1,2}\.\d+)\s*(?:,|،|%2C)\s*\+?(-?\d{1,3}\.\d+)',
    caseSensitive: false,
  ).firstMatch(text);
  if (m == null) {
    return null;
  }
  final double latitude = double.parse(m.group(1)!);
  final double longitude = double.parse(m.group(2)!);
  return latitude.abs() <= 90 && longitude.abs() <= 180 ? (latitude, longitude) : null;
}
