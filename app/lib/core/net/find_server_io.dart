import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:ajdabiya_play/core/net/address_text.dart';

const bool canFindServer = true;

/// How many computers are asked at the same time.
const int _atOnce = 64;

final RegExp _wifi = RegExp('^(wlan|swlan|softap|ap|wi-?fi|eth|en)', caseSensitive: false);

/// Asks every computer on this phone's Wi-Fi whether it runs the server.
///
/// Returns the address of the first that does, or null after a few seconds.
/// Only copies for trying offer this (see `ServerAddress.editable`).
Future<String?> findServer() async {
  final Queue<String> hosts = Queue<String>.of(await _nearby());
  final HttpClient client = HttpClient()..connectionTimeout = const Duration(milliseconds: 1200);
  final Completer<String?> found = Completer<String?>();

  Future<void> ask() async {
    while (!found.isCompleted && hosts.isNotEmpty) {
      final String base = 'http://${hosts.removeFirst()}:8000';
      if (await _isServer(client, base) && !found.isCompleted) {
        found.complete(base);
      }
    }
  }

  unawaited(
    Future.wait(<Future<void>>[for (int i = 0; i < _atOnce; i++) ask()]).whenComplete(() {
      if (!found.isCompleted) {
        found.complete(null);
      }
    }),
  );
  final String? base = await found.future;
  client.close(force: true);
  return base;
}

/// The other addresses of the Wi-Fi this phone is on. Never those of the
/// mobile data network: the neighbours there are strangers.
Future<List<String>> _nearby() async {
  try {
    final List<NetworkInterface> all = await NetworkInterface.list(type: InternetAddressType.IPv4);
    return <String>[
      for (final NetworkInterface one in all)
        if (_wifi.hasMatch(one.name))
          for (final InternetAddress own in one.addresses) ...neighbours(own.address),
    ];
  } on Object {
    return const <String>[]; // No network at all.
  }
}

Future<bool> _isServer(HttpClient client, String base) async {
  Future<Object?> ask() async {
    final HttpClientRequest request = await client.getUrl(Uri.parse('$base/api/v1/health/'));
    final HttpClientResponse response = await request.close();
    return jsonDecode(await response.transform(utf8.decoder).join());
  }

  try {
    final Object? answer = await ask().timeout(const Duration(seconds: 3));
    return answer is Map<String, dynamic> && answer['name'] == 'AjdabiyaPlay';
  } on Object {
    return false; // Nobody there, or another program.
  }
}
