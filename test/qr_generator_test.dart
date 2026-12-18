import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zatca/resources/qr_generator.dart';

/// Walks a TLV byte stream (one-byte tag, one-byte length) into tag -> bytes.
Map<int, List<int>> _decodeTlv(List<int> bytes) {
  final Map<int, List<int>> out = {};
  int i = 0;
  while (i < bytes.length) {
    final tag = bytes[i++];
    final len = bytes[i++];
    out[tag] = bytes.sublist(i, i + len);
    i += len;
  }
  return out;
}

void main() {
  group('generateTlv length limits', () {
    test(
      'a long Arabic seller name (128-255 bytes) uses one length byte and round-trips',
      () {
        // An ordinary Saudi trade name: each Arabic letter is two bytes in UTF-8.
        const name =
            'مؤسسة التقنية المتقدمة للتجارة والمقاولات العامة بالمنطقة الوسطى المحدودة';
        final nameBytes = utf8.encode(name);
        expect(nameBytes.length, inInclusiveRange(128, 255));

        final bytes = base64.decode(
          tlvToBase64(generateTlv({1: name, 2: '300000000000003'})),
        );

        expect(bytes[0], 1);
        expect(bytes[1], nameBytes.length); // one unsigned byte, no 0x81 prefix
        final tlv = _decodeTlv(bytes);
        expect(utf8.decode(tlv[1]!), name);
        expect(utf8.decode(tlv[2]!), '300000000000003');
      },
    );

    test('accepts a value of exactly 255 bytes', () {
      final value = List<int>.filled(255, 0x41);
      final bytes = base64.decode(tlvToBase64(generateTlv({1: value, 2: 'x'})));
      expect(bytes[1], 255);
      expect(_decodeTlv(bytes)[2], utf8.encode('x'));
    });

    test(
      'rejects a value longer than 255 bytes instead of corrupting the QR',
      () {
        final value = 'ب' * 128; // 256 bytes in UTF-8
        expect(() => generateTlv({1: value}), throwsArgumentError);
      },
    );

    test('rejects raw values that are not bytes', () {
      expect(
        () => generateTlv({
          8: <int>[1, 256, 3],
        }),
        throwsArgumentError,
      );
    });

    test('rejects tags that do not fit in one byte', () {
      expect(() => generateTlv({256: 'x'}), throwsArgumentError);
    });
  });
}
