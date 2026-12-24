import 'package:ajdabiya_play/data/logic/app_link.dart';
import 'package:ajdabiya_play/data/logic/map_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Shared links', () {
    const String id = '01a2a906-8975-7ffd-985e-492cdd5a3c3a';

    test('every kind, in every form', () {
      expect(readLink('ajdabiyaplay://open/p/$id'), (LinkKind.post, id));
      expect(readLink('https://ajdabiyaplay.ly/m/$id'), (LinkKind.match, id));
      expect(readLink('/v/$id'), (LinkKind.venue, id));
      expect(readLink('/t/$id/'), (LinkKind.tournament, id));
      expect(readLink('ajdabiyaplay://open/u/youssef.mb'), (LinkKind.person, 'youssef.mb'));
    });

    test('anything else opens nothing', () {
      for (final String other in <String>[
        '/',
        '',
        '/p/',
        '/x/$id',
        '/p/$id/edit',
        '/p/a b',
        'https://ajdabiyaplay.ly',
      ]) {
        expect(readLink(other), isNull, reason: '"$other"');
      }
    });
  });

  group('A place pasted from a map', () {
    test('two numbers, or an address that holds them', () {
      expect(mapPoint('30.7554, 20.2263'), (30.7554, 20.2263));
      expect(mapPoint('30.7554،20.2263'), (30.7554, 20.2263), reason: 'Arabic comma');
      expect(mapPoint('https://www.google.com/maps/@30.7601,20.2301,17z'), (30.7601, 20.2301));
      expect(mapPoint('https://maps.google.com/?q=30.7601%2C20.2301'), (30.7601, 20.2301));
      expect(mapPoint('-33.8568, 151.2153'), (-33.8568, 151.2153));
    });

    test('nothing usable', () {
      for (final String bad in <String>[
        '',
        'ملعب الواحة',
        'https://maps.app.goo.gl/abc123',
        '30, 20',
        '95.5, 20.1',
      ]) {
        expect(mapPoint(bad), isNull, reason: '"$bad"');
      }
    });
  });
}
