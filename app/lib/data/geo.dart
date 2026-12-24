import 'package:ajdabiya_play/core/util/bi.dart';

/// A city or one of its districts. The list comes from the server, where the
/// team adds a city when the app opens there.
class Place {
  const Place(this.id, this.name);

  final String id;
  final Bi name;
}

class City extends Place {
  const City(super.id, super.name, this.districts);

  final List<Place> districts;
}
