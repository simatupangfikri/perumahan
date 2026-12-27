import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:perumahan/app/data/resident_service.dart';
import 'package:perumahan/app/modules/gate/pass.dart';
import 'package:perumahan/app/modules/services/community_view.dart';
import 'memory_vault.dart';

void main() {
  test('QR patroli tidak tertukar dengan QR tamu', () {
    final code = "PH-PATROL-1:${'a' * 64}";
    final qr = passMatrix(code);
    final size = (qr.moduleCount + 8) * 6;
    final image = img.Image(width: size, height: size);
    for (final pixel in image) {
      final x = pixel.x ~/ 6 - 4, y = pixel.y ~/ 6 - 4;
      final shade = x >= 0 &&
              y >= 0 &&
              x < qr.moduleCount &&
              y < qr.moduleCount &&
              qr.isDark(y, x)
          ? 0
          : 255;
      pixel.setRgb(shade, shade, shade);
    }
    final png = img.encodePng(image);
    expect(decodePatrolCode(png), code);
    expect(decodePass(png), isNull);
  });
  for (final manager in [true, false]) {
    testWidgets(
        'Peringatan patroli di ponsel untuk ${manager ? "koordinator" : "petugas"}',
        (tester) async {
      tester.view.physicalSize = const Size(360, 750);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final sent = <RowData>[];
      final api =
          GoClient(Uri.parse('http://localhost:8080/api/v1'), MemoryVault(),
              httpClient: MockClient((r) async {
        expect(r.url.path, endsWith('/patrols'));
        if (r.method == 'POST') {
          sent.add(jsonDecode(r.body) as RowData);
          return http.Response('{}', 200);
        }
        return http.Response(
            jsonEncode({
              'now': 1780000000,
              'manager': manager,
              'routes': [],
              'shifts': [],
              'runs': [
                {
                  'id': 's',
                  'guard': 'Petugas 1',
                  'post': 'Gerbang',
                  'name': 'Rute timur',
                  'mine': !manager,
                  'status': 'active',
                  'start': 1779998000,
                  'deadline': 1780000500,
                  'checked_in': '2026-05-28T10:15:00Z',
                  'checked_out': '',
                  'reason': '',
                  'can_cancel': false,
                  'checks': [
                    {
                      'id': 'c',
                      'name': 'Pagar',
                      'due': 1779999000,
                      'scanned': 0,
                      'note': '',
                      'reviewed': 0,
                      'attention': true,
                      'can_scan': !manager,
                      'can_review': manager,
                      'escalated': 1780000000,
                      'missed': 1779999100,
                      'reminded': 0
                    }
                  ]
                }
              ]
            }),
            200);
      }));
      final sync = LiveSync(api);
      Get.put(ResidentService(api, sync));
      addTearDown(api.dispose);
      addTearDown(sync.dispose);
      addTearDown(() => Get.reset());
      final estate = Estate({
        'role': 'security',
        'residential_id': 'e',
        if (manager) 'duty': 'coordinator'
      }, []);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Builder(
                  builder: (ctx) => TextButton(
                      onPressed: () => openAttention(ctx, estate, {
                            'topic': 'shifts',
                            if (manager)
                              'kind': 'patrol_attention'
                            else
                              'section': 'patrol'
                          }),
                      child: const Text('Buka'))))));
      Future<void> tap(String text) async {
        final f = find.text(text).last;
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap('Buka');
      expect(find.text('Buat rute'), manager ? findsOneWidget : findsNothing);
      expect(find.textContaining('Terlewat'), findsOneWidget);
      if (manager) {
        await tap('Tindak lanjuti');
        await tester.enterText(
            find.byType(TextFormField).first, 'Periksa ulang besok');
        await tap('Konfirmasi');
        expect(sent.single, {
          'action': 'review',
          'id': 'c',
          'seen': 0,
          'note': 'Periksa ulang besok'
        });
      } else {
        await tap('Periksa titik');
        expect(find.text('Pindai QR titik'), findsOneWidget);
        expect(find.text('Foto kondisi lokasi'), findsOneWidget);
        await tap('Kirim pemeriksaan');
        expect(sent, isEmpty);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
