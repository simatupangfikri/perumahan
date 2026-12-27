import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/community_service.dart';
import 'package:perumahan/app/data/resident_service.dart';
import 'package:perumahan/app/modules/services/community_view.dart';
import 'memory_vault.dart';

void main() {
  test('Nominal pengajuan, persetujuan sebagian dan dokumen per tahap',
      () async {
    final sent = <RowData>[];
    final api =
        GoClient(Uri.parse('http://localhost:8080/api/v1'), MemoryVault(),
            httpClient: MockClient((r) async {
      if (r.url.path.endsWith('/login')) {
        return http.Response(
            '{"user":{"id":"me"},"access_token":"tok","expires_at":"2099-01-01T00:00:00Z"}',
            200);
      }
      if (r.method == 'POST') {
        sent.add(jsonDecode(r.body) as RowData);
        return http.Response('{}', 200);
      }
      expect(r.url.queryParameters['part'], '7');
      return http.Response.bytes([1, 2, 3], 200,
          headers: {
            'content-type':
                r.url.path.endsWith('/proof') ? 'image/jpeg' : 'application/pdf'
          });
    }));
    final sync = LiveSync(api);
    addTearDown(api.dispose);
    addTearDown(sync.dispose);
    await api.login(email: 'owner@example.test', password: 'local');
    final service = ResidentService(api, sync);
    await service.confirmDue('e', 'd', 'A7', amount: 60000, expected: 100000);
    await service.reviewPayment(
        'e',
        {
          'id': 'd',
          'user_id': 'other',
          'amount': 100000,
          'proposed': 60000,
          'due_confirmations': {'created_at': 'v1'}
        },
        true,
        '');
    expect(
        sent.first, {'reference': 'A7', 'amount': 60000, 'expected': 100000});
    expect(sent.last,
        {'amount': 60000, 'submitted_at': 'v1', 'approve': true, 'reason': ''});
    for (final kind in ['proof', 'receipt']) {
      expect(await api.request('GET', '/residentials/e/dues/d/$kind?part=7'),
          [1, 2, 3]);
    }
  });
  testWidgets(
      'Gabungkan dua transfer lintas bulan tanpa membuat jurnal tambahan',
      (tester) async {
    final sent = <RowData>[];
    final api =
        GoClient(Uri.parse('http://localhost:8080/api/v1'), MemoryVault(),
            httpClient: MockClient((r) async {
      if (r.method == 'POST') {
        sent.add(jsonDecode(r.body) as RowData);
        return http.Response('{}', 200);
      }
      expect(r.url.queryParameters['month'], '2025-01');
      return http.Response(
          jsonEncode(r.url.path.endsWith('/pool')
              ? {
                  'version': 'p1',
                  'rows': [
                    for (final i in [1, 2])
                      {
                        'id': 'b$i',
                        'reference': 'R$i',
                        'account': 'BNK',
                        'day': '2025-0$i-01',
                        'amount': i == 1 ? 60000 : 40000,
                        'entry': '',
                        'description': 'Bank'
                      }
                  ],
                  'entries': [
                    {
                      'id': 'receipt-1',
                      'description': 'Iuran',
                      'kind': 'income',
                      'day': '2025-02-15',
                      'amount': 100000,
                      'reference': 'A',
                      'bank': ''
                    }
                  ]
                }
              : {
                  'version': 'v1',
                  'month': '2025-01',
                  'closing': 0,
                  'through': '',
                  'remaining': 1,
                  'cash': 0,
                  'bank': 0,
                  'earlier': '',
                  'entries': [],
                  'rows': [
                    for (final ref in ['B01', 'B02'])
                      {
                        'id': ref,
                        'account': 'Bank',
                        'reference': ref,
                        'description': 'Transaksi',
                        'day': '2025-01-01',
                        'amount': 10000,
                        'entry': ''
                      }
                  ],
                  'requests': [],
                  'history': []
                }),
          200);
    }));
    final sync = LiveSync(api);
    Get.put(ResidentService(api, sync));
    addTearDown(api.dispose);
    addTearDown(sync.dispose);
    addTearDown(() => Get.reset());
    final estate = Estate({'role': 'owner', 'residential_id': 'e'}, []);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (c) => TextButton(
                    onPressed: () =>
                        openBook(c, estate, initial: '2025-01', bank: 'B01'),
                    child: const Text('Buka'))))));
    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Buka'));
    expect(find.textContaining('B01'), findsOneWidget);
    expect(find.textContaining('B02'), findsNothing);
    await tap(find.text('Tampilkan semua mutasi'));
    expect(find.textContaining('B02'), findsOneWidget);
    await tap(find.text('Alokasi lintas bulan'));
    await tap(find.textContaining('R1'));
    await tap(find.textContaining('Iuran'));
    expect(find.text('Total belum sama.'), findsOneWidget);
    await tap(find.textContaining('R2'));
    await tap(find.text('Periksa alokasi'));
    await tester.enterText(find.byType(TextFormField).first, 'Bukti cocok');
    await tap(find.text('Simpan alokasi'));
    expect(sent.single, {
      'action': 'settle',
      'version': 'v1',
      'pool_version': 'p1',
      'bank_ids': ['b1', 'b2'],
      'entry_ids': ['receipt-1'],
      'month': '2025-01',
      'reason': 'Bukti cocok'
    });
  });
}
