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

  test('what cannot be one does not', () {
    for (final String bad in <String>['', '   ', 'ftp://x', 'http://', '://', 'ajdabiyaplay://open']) {
      expect(readAddress(bad), isNull, reason: '"$bad"');
    }
  });
}
