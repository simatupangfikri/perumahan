import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:zxing2/qrcode.dart' as zx;

String? decodeQrText(Uint8List bytes) {
  try {
    final image = img.decodeImage(bytes);
    if (image == null) return null;
    final source = zx.RGBLuminanceSource(
      image.width,
      image.height,
      image
          .convert(format: img.Format.uint8, numChannels: 4)
          .getBytes(order: img.ChannelOrder.bgra)
          .buffer
          .asInt32List(),
    );
    final result = zx.QRCodeReader()
        .decode(zx.BinaryBitmap(zx.HybridBinarizer(source)))
        .text;
    return result;
  } catch (_) {
    return null;
  }
}
