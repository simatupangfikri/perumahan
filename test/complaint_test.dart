import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/resident_service.dart';
import 'package:perumahan/widgets/complaint_view.dart';

import 'memory_vault.dart';

void main() {
  test('Filter hanya menyertakan pengaduan yang relevan', () {
    final row = {'cycle': 2, 'status': 'Selesai', 'escalated': 50, 'stars': 0};
    expect(matchesReport(row, 'Dieskalasikan'), isFalse);
    expect(matchesReport(row, 'Diajukan ulang'), isTrue);
    expect(matchesReport(row, 'Belum dinilai'), isTrue);
    expect(
      matchesReport({...row, 'status': 'Diproses'}, 'Dieskalasikan'),
      isTrue,
    );
    expect(matchesReport({...row, 'stars': 3}, 'Belum dinilai'), isFalse);
  });

  testWidgets(
    'Pelapor menilai sekali dan melihat riwayat setelah mengajukan ulang',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(340, 730);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final requests = <RowData>[];
      final cycle = <String, dynamic>{
        'cycle': 1,
        'opened': 100,
        'deadline': 10000,
        'finished': 400,
        'escalated': 0,
        'ticket': 0,
        'reason': '',
        'result': 'Saluran bersih',
        'stars': 0,
        'review': '',
        'rated': 0,
      };
      final cycles = [cycle];
      final client = GoClient(
        Uri.parse('https://example.test/api/v1'),
        MemoryVault(),
        httpClient: MockClient((r) async {
          if (r.method == 'POST') {
            final body = jsonDecode(r.body) as RowData;
            requests.add(body);
            if (r.url.path.endsWith('/rating')) {
              cycle.addAll({...body, 'rated': 500});
            } else if (r.url.path.endsWith('/reopen')) {
              cycles.insert(0, {
                ...cycle,
                'cycle': 2,
                'finished': 0,
                'result': '',
                'stars': 0,
                'reason': body['reason'],
              });
            }
            return http.Response('{}', 200);
          }
          return http.Response(
            jsonEncode({
              'status': cycles.length == 1 ? 'Selesai' : 'Menunggu',
              'cycles': cycles,
              'photos': [],
            }),
            200,
          );
        }),
      );
      final sync = LiveSync(client);
      addTearDown(client.dispose);
      addTearDown(sync.dispose);
      final service = ResidentService(client, sync);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => openReport(ctx, service, 'estate', {
                  'id': 'r',
                  'category': 'Lainnya',
                  'title': 'Mampet',
                  'description': 'Tersumbat',
                  'location': 'Taman',
                }),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(String title) async {
        await tester.ensureVisible(find.text(title));
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
      }

      await tap('Buka');
      await tap('Beri penilaian');
      await tap('Kirim penilaian');
      expect(find.text('Pilih jumlah bintang.'), findsOneWidget);
      expect(requests, isEmpty);
      await tester.tap(find.byTooltip('4 bintang'));
      await tester.enterText(find.byType(TextFormField), 'Cepat');
      await tap('Kirim penilaian');
      expect(requests.single, {'cycle': 1, 'stars': 4, 'review': 'Cepat'});
      expect(find.text('Beri penilaian'), findsNothing);
      await tap('Ajukan ulang');
      expect(find.text('Lampirkan foto kondisi terbaru'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'Kembali tersumbat');
      await tap('Kirim pengajuan ulang');
      expect(requests.last, {'cycle': 1, 'reason': 'Kembali tersumbat'});
      expect(find.text('Penanganan ke-2'), findsOneWidget);
      expect(find.text('Cepat'), findsOneWidget);
      expect(find.text('Ajukan ulang'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
