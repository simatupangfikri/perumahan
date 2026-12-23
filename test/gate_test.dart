import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/modules/gate/pass.dart';
import 'package:perumahan/app/data/resident_service.dart';
import 'package:perumahan/app/data/gate_service.dart';

import 'memory_vault.dart';

void main() {
  test('QR yang dibuat dapat dibaca langsung tanpa mengirim gambar', () {
    const code = '0123456789abcdef0123456789abcdef';
    final qr = passMatrix(code);
    final size = (qr.moduleCount + 8) * 8;
    final image = img.Image(width: size, height: size);
    for (final p in image) {
      final x = p.x ~/ 8 - 4, y = p.y ~/ 8 - 4;
      final dark =
          x >= 0 &&
          y >= 0 &&
          x < qr.moduleCount &&
          y < qr.moduleCount &&
          qr.isDark(y, x);
      p.setRgb(dark ? 0 : 255, dark ? 0 : 255, dark ? 0 : 255);
    }
    expect(decodePass(img.encodePng(image)), code);
    expect(decodePass(Uint8List(5)), isNull);
  });
  test('Darurat gagal saat offline tidak masuk antrean', () async {
    final api = GoClient(
      Uri.parse('http://localhost/api/v1'),
      MemoryVault(),
      httpClient: MockClient((request) async {
        expect(request.url.path, '/api/v1/residentials/e/emergencies');
        throw http.ClientException('offline');
      }),
    );
    final sync = LiveSync(api);
    final gate = GateService(ResidentService(api, sync), 'e');
    await expectLater(
      gate.raise('Medis', 'A1'),
      throwsA(
        isA<ApiError>().having(
          (e) => e.message,
          'status',
          contains('belum terkonfirmasi'),
        ),
      ),
    );
    expect(sync.outbox.pending.value, 0);
    await sync.dispose();
    await api.dispose();
  });
}
