import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kia_vpn/services/qr_reader.dart';
import 'package:zxing2/qrcode.dart';

Uint8List _qrPng(String text, {int scale = 8, int quiet = 4}) {
  final code = Encoder.encode(text, ErrorCorrectionLevel.m);
  final m = code.matrix!;
  final n = m.width + quiet * 2;
  final im = img.Image(width: n * scale, height: n * scale, numChannels: 3);
  img.fill(im, color: img.ColorRgb8(255, 255, 255));
  for (var y = 0; y < m.height; y++) {
    for (var x = 0; x < m.width; x++) {
      if (m.get(x, y) == 1) {
        img.fillRect(im, x1: (x + quiet) * scale, y1: (y + quiet) * scale, x2: (x + quiet + 1) * scale - 1, y2: (y + quiet + 1) * scale - 1, color: img.ColorRgb8(0, 0, 0));
      }
    }
  }
  return Uint8List.fromList(img.encodePng(im));
}

void main() {
  test('reads a QR picture back to its text', () {
    const t = 'ss://Y2hhY2hhMjAtaWV0Zi1wb2x5MTMwNTpwYXNz@203.0.113.7:8388/?outline=1#Test';
    expect(decodeQr(_qrPng(t)), t);
  });

  test('a picture without a code gives null', () {
    final im = img.Image(width: 200, height: 200, numChannels: 3);
    img.fill(im, color: img.ColorRgb8(200, 200, 200));
    expect(decodeQr(Uint8List.fromList(img.encodePng(im))), isNull);
    expect(decodeQr(Uint8List.fromList([1, 2, 3])), isNull);
  });
}
