import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/resident_service.dart';
import 'package:perumahan/app/modules/services/community_view.dart';
import 'memory_vault.dart';

void main() {
  for (final owner in [true, false]) {
    testWidgets('Stok di ponsel untuk ${owner ? "pengelola" : "bendahara"}',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final sent = <RowData>[];
      final api =
          GoClient(Uri.parse('http://localhost:8080/api/v1'), MemoryVault(),
              httpClient: MockClient((r) async {
        if (r.method == 'POST') {
          expect(r.url.path, endsWith('/desk/supply'));
          sent.add(jsonDecode(r.body) as RowData);
          return http.Response('{}', 200);
        }
        expect(r.url.queryParameters['section'], 'stock');
        return http.Response(
            jsonEncode({
              'sections': [
                {'key': 'stock', 'label': 'Persediaan dan pengadaan'}
              ],
              'editor': owner,
              'items': [],
              'forms': [],
              'today': '2026-12-27',
              'supply': {
                'parts': [
                  {
                    'name': 'Lampu',
                    'sku': 'L25',
                    'unit': 'buah',
                    'qty': 1,
                    'incoming': 2,
                    'minimum': 2,
                    'version': 1,
                    'low': true
                  }
                ],
                'vendors': [
                  {
                    'id': 'v',
                    'active': true,
                    'name': 'CV Terang',
                    'specialty': 'Listrik',
                    'phone': '123'
                  }
                ],
                'tickets': [
                  {
                    'id': 'a',
                    'title': 'Penerangan pos',
                    'version': 3,
                    'used': {}
                  }
                ],
                'orders': [
                  {
                    'id': 'p',
                    'number': 'PO-25',
                    'supplier': 'CV Terang',
                    'vendor': 'v',
                    'due': '2026-12-21',
                    'state': 'ordered',
                    'note': 'Lampu',
                    'total': 100,
                    'accepted': 0,
                    'bill': '',
                    'lines': [
                      {'sku': 'L25', 'qty': 2, 'price': 50}
                    ]
                  }
                ]
              }
            }),
            200);
      }));
      final sync = LiveSync(api);
      Get.put(ResidentService(api, sync));
      addTearDown(api.dispose);
      addTearDown(sync.dispose);
      addTearDown(() => Get.reset());
      final estate = Estate({
        'role': owner ? 'owner' : 'resident',
        if (!owner) 'duty': 'treasurer',
        'residential_id': 'e'
      }, []);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Builder(
                  builder: (ctx) => TextButton(
                      onPressed: () => openAttention(
                          ctx, estate, {'topic': 'desk', 'kind': 'stock_low'}),
                      child: const Text('Buka'))))));
      Future<void> hit(String name) async {
        final finder = name == 'Tambah baris barang'
            ? find.byType(DropdownButton<String>).last
            : find.text(name).last;
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await hit('Buka');
      expect(find.textContaining('L25'), findsOneWidget);
      expect(find.text('Tambah barang'), owner ? findsOneWidget : findsNothing);
      await hit('Pesanan');
      expect(find.textContaining('PO-25'), findsOneWidget);
      expect(find.text('Terima barang'), owner ? findsOneWidget : findsNothing);
      await hit('Vendor');
      expect(find.text('CV Terang'), findsOneWidget);
      await hit('Tiket');
      if (owner) {
        await hit('Pakai barang');
        await tester.enterText(find.byType(TextFormField).at(0), 'REF');
        await tester.enterText(find.byType(TextFormField).at(1), 'Pos depan');
        await hit('Tambah baris barang');
        await hit('L25 · Lampu (buah)');
        await hit('Simpan');
        expect(sent.single, {
          'action': 'use',
          'version': 3,
          'id': 'a',
          'reference': 'REF',
          'note': 'Pos depan',
          'lines': [
            {'sku': 'L25', 'qty': 1}
          ]
        });
      } else {
        expect(find.text('Pakai barang'), findsNothing);
        expect(sent, isEmpty);
      }
      await hit('Riwayat');
      expect(tester.takeException(), isNull);
    });
  }
}
