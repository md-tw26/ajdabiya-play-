/// Without spaces around it or slashes at its end.
String tidyAddress(String address) => address.trim().replaceAll(RegExp(r'/+$'), '');

/// Reads what a person typed as the server's address: "192.168.1.5" means port
/// 8000 over http. Null when it cannot be an address.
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
  final bool bare = uri.scheme == 'http' && !uri.hasPort;
  return tidyAddress((bare ? uri.replace(port: 8000) : uri).toString());
}
