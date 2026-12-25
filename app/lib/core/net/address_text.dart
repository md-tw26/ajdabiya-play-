/// Without spaces around it or slashes at its end.
String tidyAddress(String address) => address.trim().replaceAll(RegExp(r'/+$'), '');

/// Reads what a person typed as the server's address. "192.168.1.5" is a
/// computer nearby: port 8000 over http. "play.example.ly" is on the internet:
/// https. Null when it cannot be an address.
String? readAddress(String typed) {
  String text = tidyAddress(typed);
  if (text.isEmpty || text.endsWith(':')) {
    return null; // Nothing, or "http://" with nothing after it.
  }
  if (!text.contains('://')) {
    text = 'http://$text';
  }
  final Uri? uri = Uri.tryParse(text);
  if (uri == null || uri.host.isEmpty || !<String>['http', 'https'].contains(uri.scheme)) {
    return null;
  }
  final Uri full = uri.scheme == 'https' || uri.hasPort
      ? uri
      : _onInternet(uri.host)
      ? uri.replace(scheme: 'https')
      : uri.replace(port: 8000);
  return tidyAddress(full.toString());
}

/// "play.example.ly", but not "192.168.1.5", "localhost" or "laptop.local".
bool _onInternet(String host) {
  final String last = host.split('.').last;
  return last.length < host.length && last != 'local' && int.tryParse(last) == null;
}

/// The other addresses of the home network that [own] is on, the nearest
/// first, because a router hands them out in order. Empty when [own]
/// ("192.168.1.7") is not an address of a home network.
List<String> neighbours(String own) {
  final List<int> part = <int>[for (final String p in own.split('.')) int.tryParse(p) ?? -1];
  if (part.length != 4 || part.any((int p) => p < 0 || p > 255)) {
    return const <String>[];
  }
  final bool home = switch (part) {
    [192, 168, _, _] || [10, _, _, _] => true,
    [172, final int second, _, _] => second >= 16 && second <= 31,
    _ => false,
  };
  if (!home) {
    return const <String>[];
  }
  final String net = part.take(3).join('.');
  return <String>[
    for (int step = 1; step < 255; step++)
      for (final int last in <int>[part[3] - step, part[3] + step])
        if (last >= 1 && last <= 254) '$net.$last',
  ];
}
