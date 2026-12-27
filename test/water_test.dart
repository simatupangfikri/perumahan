import 'dart:convert';
import 'package:flutter/services.dart';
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
    testWidgets(
        'Meter air bulanan untuk ${owner ? "pengelola" : "warga"} di ponsel',
        (tester) async {
      tester.view.physicalSize = const Size(360, 770);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const channel = MethodChannel('perumahan/documents');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
          channel,
          (call) async => base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII='));
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final sent = <RowData>[];
      final periods = <String>[];
      const preview = {
        'token': 'snapshot',
        'units': 13,
        'carry': 7,
        'total': 29000,
        'spike': false,
        'lines': [
          {'units': 10, 'rate': 2000, 'amount': 20000},
          {'units': 3, 'rate': 3000, 'amount': 9000}
        ]
      };
      final api =
          GoClient(Uri.parse('http://localhost:8080/api/v1'), MemoryVault(),
              httpClient: MockClient((r) async {
        if (r.url.path.endsWith('/desk')) {
          expect(r.url.queryParameters['section'], 'utility');
          return http.Response(
              jsonEncode({
                'sections': [
                  {'key': 'utility', 'label': 'Meter air'}
                ],
                'items': [],
                'forms': []
              }),
              200);
        }
        expect(r.url.path, endsWith('/desk/water'));
        if (r.method == 'POST') {
          final body = jsonDecode(r.body) as RowData;
          sent.add(body);
          return http.Response(
              jsonEncode(
                  body['action'] == 'preview' ? preview : {'id': 'entry'}),
              200);
        }
        final month = r.url.queryParameters['month'] ?? '2026-12';
        periods.add(month);
        return http.Response(
            jsonEncode({
              'today': '2026-12-27',
              'month': month,
              'owner': owner,
              'tariff': {
                'id': 't',
                'month': '2026-12',
                'note': '',
                'tiers': [
                  {'upto': 10, 'rate': 2000},
                  {'upto': 0, 'rate': 3000}
                ]
              },
              'homes': [
                if (owner)
                  {
                    'id': 'h',
                    'payer': 'u',
                    'name': 'Penghuni',
                    'label': 'A / 1',
                    'serial': 'M2',
                    'last_day': '2026-12-01',
                    'version': 'rev',
                    'previous': 3,
                    'carry': 7,
                    'pending': false
                  }
              ],
              'readings': [
                if (!owner || sent.length == 2)
                  {
                    ...preview,
                    'id': 'r',
                    'day': '2026-12-27',
                    'state': '',
                    'note': '',
                    'due': '',
                    'house': 'h',
                    'label': 'A / 1',
                    'payer': 'Penghuni',
                    'serial': 'M2',
                    'previous': 3,
                    'current': 9,
                    'can_cancel': owner
                  }
              ],
              'swaps': []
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
                          {'topic': 'desk', 'kind': 'utility_missing'}),
                      child: const Text('Buka'))))));
      Future<void> tap(String name) async {
        final f = find.text(name).last;
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap('Buka');
      if (owner) {
        await tap('Catat meter');
        await tester.enterText(find.byType(TextFormField).last, '9');
        await tap('Lampirkan foto meter');
        await tap('Pratinjau biaya');
        expect(find.textContaining('Total 13'), findsOneWidget);
        expect(sent.single['action'], 'preview');
        expect(sent.single.containsKey('proof'), false);
        await tap('Simpan bacaan');
        expect(sent.last['confirm'], 'snapshot');
        expect(sent.last['action'], 'read');
        expect(sent.last['previous'], 3);
        expect(sent.last['current'], 9);
        expect(sent.last['serial'], 'M2');
        expect(sent.last['proof'], isNotEmpty);
      } else {
        expect(find.textContaining('Total 13'), findsOneWidget);
        expect(find.text('Verifikasi'), findsNothing);
        expect(find.text('Atur tarif'), findsNothing);
        await tester.tap(find.byTooltip('Bulan sebelumnya'));
        await tester.pumpAndSettle();
        expect(periods.last, '2026-11');
        expect(sent, isEmpty);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
