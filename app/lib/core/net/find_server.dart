/// Looks for a server that runs on a computer on the same Wi-Fi.
library;

export 'package:ajdabiya_play/core/net/find_server_web.dart'
    if (dart.library.io) 'package:ajdabiya_play/core/net/find_server_io.dart';
