import 'package:ajdabiya_play/core/net/address_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('what people type becomes an address', () {
    expect(readAddress('192.168.1.5'), 'http://192.168.1.5:8000');
    expect(readAddress(' 192.168.1.5:9000/ '), 'http://192.168.1.5:9000');
    expect(readAddress('http://10.0.2.2'), 'http://10.0.2.2:8000');
    expect(readAddress('https://api.example.ly/'), 'https://api.example.ly');
    expect(readAddress('https://example.ly/play'), 'https://example.ly/play');
  });

  test('a name on the internet needs no https:// before it', () {
    expect(readAddress('ajdabiyaplay.onrender.com'), 'https://ajdabiyaplay.onrender.com');
    expect(readAddress(' http://Play.Example.ly/ '), 'https://play.example.ly');
    expect(readAddress('play.example.ly:8080'), 'http://play.example.ly:8080');
    expect(readAddress('localhost'), 'http://localhost:8000');
    expect(readAddress('laptop.local'), 'http://laptop.local:8000');
  });

  test('what cannot be one does not', () {
    for (final String bad in <String>['', '   ', 'ftp://x', 'http://', '://', 'ajdabiyaplay://open']) {
      expect(readAddress(bad), isNull, reason: '"$bad"');
    }
  });

  test('the other computers on a home network, the nearest first', () {
    final List<String> all = neighbours('192.168.1.7');
    expect(all.take(4), <String>['192.168.1.6', '192.168.1.8', '192.168.1.5', '192.168.1.9']);
    expect(all, hasLength(253));
    expect(all.toSet(), hasLength(253));
    expect(all, isNot(contains('192.168.1.7')));
    expect(all, containsAll(<String>['192.168.1.1', '192.168.1.254']));
    expect(neighbours('10.0.2.16'), contains('10.0.2.2'));
    expect(neighbours('172.20.10.1'), contains('172.20.10.4'));
  });

  test('strangers are left alone', () {
    for (final String own in <String>[
      '8.8.8.8',
      '100.70.1.2',
      '172.32.0.5',
      '169.254.3.4',
      'fe80::1',
      '',
      '1.2.3',
    ]) {
      expect(neighbours(own), isEmpty, reason: own);
    }
  });
}
