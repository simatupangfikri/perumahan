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
  for (final owner in [false, true]) {
    testWidgets(
        'Saldo deposit dan giliran fasilitas untuk ${owner ? "pengelola" : "warga"}',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final sent = <RowData>[];
      RowData command(String key, String title, String id) => {
            'key': key,
            'title': title,
            'fields': [
              {
                'type': 'select',
                'key': 'ref',
                'label': 'Pilihan',
                'options': [
                  {'key': id, 'label': 'Aula Timur'}
                ]
              }
            ]
          };
      final api =
          GoClient(Uri.parse('http://localhost:8080/api/v1'), MemoryVault(),
              httpClient: MockClient((r) async {
        expect(r.url.path, endsWith('/desk'));
        if (r.method == 'POST') {
          sent.add(jsonDecode(r.body) as RowData);
          return http.Response('{}', 200);
        }
        expect(r.url.queryParameters['section'], 'facility');
        const at = '2026-12-30T01:00:00Z';
        return http.Response(
            jsonEncode({
              'sections': [
                {'key': 'facility', 'label': 'Reservasi dan deposit'}
              ],
              'items': [],
              'server_time': 1780000000,
              'forms': [
                if (!owner && sent.isEmpty)
                  command('confirm_wait', 'Konfirmasi giliran', 'wait'),
                if (owner) command('refund_deposit', 'Kembalikan deposit', 'd')
              ],
              'turns': [
                if (!owner && sent.isEmpty)
                  {
                    'id': 'wait',
                    'name': 'Ade',
                    'facility': 'Aula Timur',
                    'starts_at': at,
                    'until': 1780001300,
                    'position': 1,
                    'mine': true
                  }
              ],
              'deposits': [
                {
                  'id': 'd',
                  'facility': 'Kolam',
                  'reservation': 'r',
                  'name': 'Ade',
                  'starts_at': at,
                  'balance': 25000,
                  'available': 15000,
                  'held': 10000,
                  'received': 100000,
                  'returned': 60000,
                  'deducted': 15000,
                  'history': [
                    {
                      'id': 'e',
                      'kind': 'deduct_deposit',
                      'at': 1780000000,
                      'note': 'Kursi rusak',
                      'amount': 15000,
                      'image': true,
                      'reference': 'D-42',
                      'actor': 'Pengurus'
                    }
                  ]
                }
              ],
            }),
            200);
      }));
      final sync = LiveSync(api);
      Get.put(ResidentService(api, sync));
      addTearDown(api.dispose);
      addTearDown(sync.dispose);
      addTearDown(() => Get.reset());
      final estate = Estate(
          {'role': owner ? 'owner' : 'resident', 'residential_id': 'e'}, []);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Builder(
                  builder: (ctx) => TextButton(
                      onPressed: () => openAttention(ctx, estate,
                          {'topic': 'desk', 'section': 'facility'}),
                      child: const Text('Buka'))))));
      Future<void> hit(String name) async {
        await tester.ensureVisible(find.text(name));
        await tester.pumpAndSettle();
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
      }

      await hit('Buka');
      if (!owner) {
        expect(find.textContaining('Konfirmasi sebelum'), findsOneWidget);
        await hit('Ambil giliran');
        await hit('Simpan');
        expect(sent.single, {
          'action': 'confirm_wait',
          'section': 'facility',
          'fields': {'ref': 'wait'}
        });
        expect(find.text('Ambil giliran'), findsNothing);
      }
      await hit('Kolam · Ade');
      expect(find.text('Kursi rusak'), findsOneWidget);
      expect(find.text('Lihat bukti'), findsOneWidget);
      expect(find.textContaining('15.000'), findsWidgets);
      expect(
          find.text('Kembalikan saldo'), owner ? findsOneWidget : findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    });
  }
}
