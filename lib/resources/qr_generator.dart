import 'dart:convert';
import 'dart:typed_data';

/// Generates a TLV (Tag-Length-Value) encoded string from the given data.
///
/// The `data` parameter is a map where the key is the tag (integer) and the value
/// is the associated data. The value can be a `String`, `Uint8List`, or `List<int>`.
///
/// ZATCA stores both the tag and the length in one unsigned byte each, so a
/// value can be at most 255 bytes after UTF-8 encoding. Arabic letters take two
/// bytes each, so a long Arabic seller name can reach this limit.
///
/// Throws an `ArgumentError` if the value type is unsupported, if a tag or a
/// raw byte is outside 0-255, or if a value is longer than 255 bytes. Without
/// this check the length was written as three hex digits and the whole QR
/// payload after it was silently corrupted.
///
/// Returns the TLV encoded string.
String generateTlv(Map<int, dynamic> data) {
  StringBuffer tlv = StringBuffer();

  data.forEach((tag, value) {
    if (tag < 0 || tag > 255) {
      throw ArgumentError.value(
        tag,
        'tag',
        'A TLV tag must fit in one byte (0-255)',
      );
    }
    tlv.write(tag.toRadixString(16).padLeft(2, '0')); // Tag in hex

    List<int> valueBytes;

    if (value is String) {
      valueBytes = utf8.encode(value); // String → UTF-8 bytes
    } else if (value is Uint8List || value is List<int>) {
      valueBytes = List<int>.from(value); // Treat as raw bytes
      if (valueBytes.any((b) => b < 0 || b > 255)) {
        throw ArgumentError(
          'Value for tag $tag must contain bytes in the range 0-255',
        );
      }
    } else {
      throw ArgumentError('Unsupported value type for tag $tag');
    }

    // ZATCA stores the length in one unsigned byte, so 255 is the maximum.
    if (valueBytes.length > 255) {
      throw ArgumentError.value(
        valueBytes.length,
        'value for tag $tag',
        'ZATCA QR values are limited to 255 bytes after UTF-8 encoding '
            '(the length is stored in one byte)',
      );
    }

    // Write length in hex (two digits, one byte)
    tlv.write(valueBytes.length.toRadixString(16).padLeft(2, '0'));

    // Write value bytes as hex
    for (int byte in valueBytes) {
      tlv.write(byte.toRadixString(16).padLeft(2, '0'));
    }
  });

  return tlv.toString();
}

/// Converts a TLV encoded string to a Base64 encoded string.
///
/// The `tlv` parameter is a string containing the TLV encoded data.
/// Returns the Base64 encoded representation of the TLV data.
String tlvToBase64(String tlv) {
  List<int> bytes = [];

  for (int i = 0; i < tlv.length; i += 2) {
    String hexStr = tlv.substring(i, i + 2);
    int byte = int.parse(hexStr, radix: 16);
    bytes.add(byte);
  }

  return base64Encode(Uint8List.fromList(bytes));
}
