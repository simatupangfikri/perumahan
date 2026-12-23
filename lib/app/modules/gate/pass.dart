import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:qr/qr.dart';
import 'package:zxing2/qrcode.dart' as zx;

import '../../data/gate_service.dart';
import '../../data/resident_service.dart';
import '../../services/auth_service.dart';

QrImage passMatrix(String code) => QrImage(
      QrCode(
        payload: QrPayload.fromString(code),
        errorCorrectLevel: QrErrorCorrectLevel.medium,
      ),
    );
String? decodePass(Uint8List bytes) {
  try {
    final image = img.decodeImage(bytes);
    if (image == null) return null;
    final source = zx.RGBLuminanceSource(
      image.width,
      image.height,
      image
          .convert(numChannels: 4)
          .getBytes(order: img.ChannelOrder.bgra)
          .buffer
          .asInt32List(),
    );
    final result = zx.QRCodeReader()
        .decode(zx.BinaryBitmap(zx.HybridBinarizer(source)))
        .text;
    return RegExp(r'^[a-f0-9]{32}$').hasMatch(result) ? result : null;
  } catch (_) {
    return null;
  }
}

class _PassPainter extends CustomPainter {
  _PassPainter(String code) : matrix = passMatrix(code);
  final QrImage matrix;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final length = matrix.moduleCount;
    final width = size.shortestSide / (length + 8);
    final paint = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (var y = 0; y < length; y++) {
      for (var x = 0; x < length; x++) {
        if (matrix.isDark(y, x)) {
          canvas.drawRect(
            Rect.fromLTWH((x + 4) * width, (y + 4) * width, width, width),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PassPainter oldDelegate) => oldDelegate.matrix != matrix;
}

Future<void> showPass(BuildContext context, RowData row) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('QR · ${row["guest_name"]}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Sekali masuk · ${row["visit_date"]} WIB'),
              AspectRatio(
                aspectRatio: 1,
                child: CustomPaint(painter: _PassPainter(row['code'])),
              ),
              SelectableText(row['code'], textAlign: TextAlign.center),
              const SizedBox(height: 12),
              const Text('Bagikan hanya kepada tamu ini.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );

class CheckPass extends StatefulWidget {
  const CheckPass(this.gate, {super.key});
  final GateService gate;
  @override
  State<CheckPass> createState() => _CheckPassState();
}

class _CheckPassState extends State<CheckPass> {
  final code = TextEditingController();
  RowData? visit;
  bool busy = false;
  String? error;
  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> check([ImageSource? source]) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (source != null) {
        final file = await ImagePicker().pickImage(
          source: source,
          maxWidth: 1600,
          maxHeight: 1600,
          requestFullMetadata: false,
        );
        if (file == null) return;
        final value = await compute(decodePass, await file.readAsBytes());
        if (!mounted) return;
        code.text = value ?? '';
      }
      if (!RegExp(r'^[a-f0-9]{32}$').hasMatch(code.text.trim())) {
        throw const ApiError(
          'QR tidak terbaca. Ambil foto lebih dekat atau masukkan kode.',
        );
      }
      if (visit == null) {
        visit = await widget.gate.check(code.text.trim());
      } else {
        await widget.gate.update(
          'visits',
          visit!['id'],
          'arrival',
          code: code.text.trim(),
        );
        if (mounted) Navigator.pop(context, true);
      }
    } catch (e) {
      error = e is ApiError || e is Offline
          ? appError(e)
          : 'Tidak dapat membaca foto. Periksa izin kamera atau masukkan kode.';
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !busy,
        child: Scaffold(
          appBar: AppBar(title: const Text('Periksa QR tamu')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (visit case final v?) ...[
                  Text(
                    v['guest_name'],
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text(
                      '${v["purpose"]} · ${v["host"]}\n${v["visit_date"]} WIB'),
                  Text(
                    v['plate'] == ''
                        ? 'Tanpa kendaraan'
                        : '${v["vehicle_type"]} · ${v["plate"]}',
                  ),
                  const Text(
                    'Cocokkan identitas dan kendaraan sebelum mencatat kedatangan.',
                  ),
                ] else ...[
                  const Text(
                    'Ambil foto QR atau pilih gambar. Foto diproses di perangkat.',
                  ),
                  FilledButton.icon(
                    onPressed: busy ? null : () => check(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Foto QR'),
                  ),
                  OutlinedButton(
                    onPressed: busy ? null : () => check(ImageSource.gallery),
                    child: const Text('Pilih gambar'),
                  ),
                  TextField(
                    controller: code,
                    enabled: !busy,
                    maxLength: 32,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Atau masukkan kode',
                    ),
                  ),
                ],
                if (error != null)
                  Text(
                    error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: busy ? null : () => check(),
                  child: Text(
                    busy
                        ? 'Memproses…'
                        : visit == null
                            ? 'Periksa kode'
                            : 'Catat masuk',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
