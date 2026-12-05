import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:zxing2/qrcode.dart';

/// Reads the text of a QR code from a picture (PNG, JPEG, ...). Null when no readable code is found.
String? decodeQr(Uint8List bytes) {
  var image = img.decodeImage(bytes);
  if (image == null) return null;
  if (image.width > 1600) image = img.copyResize(image, width: 1600);
  final pixels = image.convert(numChannels: 4).getBytes(order: img.ChannelOrder.abgr).buffer.asInt32List();
  final source = RGBLuminanceSource(image.width, image.height, pixels);
  for (final binarizer in [HybridBinarizer(source), GlobalHistogramBinarizer(source)]) {
    try {
      return QRCodeReader().decode(BinaryBitmap(binarizer)).text;
    } catch (_) {
      // try the next way of turning the picture into black and white
    }
  }
  return null;
}
