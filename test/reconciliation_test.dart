import 'dart:async';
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
  testWidgets('Alokasi gabungan, konfirmasi, usulan dan riwayat',
      (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final posts = <RowData>[];
    final allocated = Completer<void>();
    final client =
        GoClient(Uri.parse('http://localhost:8080/api/v1'), MemoryVault(),
            httpClient: MockClient((r) async {
      if (r.method == 'POST') {
        posts.add(jsonDecode(r.body) as RowData);
        if (posts.length == 1) await allocated.future;
        return http.Response('{}', 200);
      }
      if (r.url.path.endsWith('reconciliations')) {
        expect(r.url.queryParameters.containsKey('before'), isFalse);
        expect(r.url.queryParameters['filter'], 'cancellations');
        return http.Response(
            jsonEncode({
              'rows': [
                {
                  'at': 1700000000,
                  'actor': 'Dita',
                  'action': 'cancel',
                  'reason': 'Berkas salah',
                  'snapshot': {'reference': 'K123'}
                }
              ],
              'next': 0
            }),
            200);
      }
      const item = {
        'day': '2023-04-07',
        'reference': 'K123',
        'kind': 'income',
        'channel': '',
        'description': 'Kebersihan'
      };
      return http.Response(
          jsonEncode({
            'month': r.url.queryParameters['month'],
            'version': 'v1',
            'closing': 65000,
            'bank': 0,
            'cash': 0,
            'through': '',
            'earlier': '',
            'remaining': 3,
            'requests': [],
            'history': [],
            'entries': [
              {...item, 'id': 'receipt-1', 'amount': 40000, 'unit': 'A1'},
              {...item, 'id': 'receipt-2', 'amount': 25000, 'unit': 'A2'}
            ],
            'rows': [
              {
                ...item,
                'id': 'bank1',
                'account': 'Bank',
                'amount': 65000,
                'entry': '',
                'rule': 'reference',
                'candidates': ['receipt-1', 'receipt-2']
              }
            ]
          }),
          200);
    }));
    final sync = LiveSync(client);
    Get.put(ResidentService(client, sync));
    addTearDown(client.dispose);
    addTearDown(sync.dispose);
    addTearDown(() => Get.reset());
    final estate = Estate({'role': 'owner', 'residential_id': 'e'}, []);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => openBook(context, estate),
                    child: const Text('Buka'))))));
    Future<void> choose(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await choose(find.text('Buka'));

    await tester.scrollUntilVisible(find.text('Cocokkan'), 180,
        scrollable: find.byType(Scrollable).first);
    await choose(find.text('Cocokkan'));
    expect(find.text('Sesuai'), findsOneWidget);
    await choose(find.byType(CheckboxListTile).last);
    await tester.drag(find.byType(ListView).last, const Offset(0, -315));
    await tester.pumpAndSettle();
    expect(
        tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed,
        isNull);
    expect(posts, isEmpty);
    await choose(find.byType(CheckboxListTile).at(1));
    await choose(find.text('Simpan alokasi'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Alokasi bank'), findsOneWidget);
    allocated.complete();
    await tester.pumpAndSettle();
    expect(find.text('Alokasi bank'), findsNothing);
    expect(posts.single['entry_ids'], containsAll(['receipt-1', 'receipt-2']));
    expect(posts.single['action'], 'allocate');
    expect(posts.single['allow_difference'], false);
    expect(posts.single['version'], 'v1');
    await tester.drag(find.byType(ListView).last, const Offset(0, 800));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Cocokkan otomatis (1)'), 180,
        scrollable: find.byType(Scrollable).first);
    await choose(find.text('Cocokkan otomatis (1)'));
    await choose(find.text('Terapkan pilihan'));
    expect(posts.last['bank_ids'], ['bank1']);
    expect(posts.last['action'], 'auto');
    await tester.drag(find.byType(ListView).last, const Offset(0, 800));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
        find.text('Riwayat alokasi dan pembatalan'), 180,
        scrollable: find.byType(Scrollable).first);
    await choose(find.text('Riwayat alokasi dan pembatalan'));
    await choose(find.textContaining('K123'));
    expect(find.text('Berkas salah'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
