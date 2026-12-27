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
  for (final role in ['owner', 'treasurer', 'auditor']) {
    testWidgets(
        'Tindak lanjut $role dari pemberitahuan dan persetujuan terpisah',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final sent = <RowData>[];
      final task = <String, dynamic>{
        'id': 't',
        'source': 'balance',
        'kind': 'balance',
        'title': 'Rina (nonaktif)',
        'object': 'payer',
        'original_day': '',
        'amount': 50000,
        'held': 30000,
        'requested_by': 'owner',
        'refund': 'requested',
        'state': 'open',
        'priority': 'normal',
        'assignee': 'owner',
        'deadline': '2026-12-02',
        'stamp': 'a1',
        'version': 2
      };
      final client =
          GoClient(Uri.parse('http://localhost:8080/api/v1'), MemoryVault(),
              httpClient: MockClient((r) async {
        expect(r.url.path, contains('/management/finance/follow'));
        if (r.method == 'POST') {
          sent.add(jsonDecode(r.body) as RowData);
          task.addAll(
              {'approved_by': 'treasurer', 'refund': 'approved', 'version': 3});
          return http.Response('{}', 200);
        }
        if (r.url.path.endsWith('/t/history')) return http.Response('[]', 200);
        return http.Response(
            jsonEncode({
              'staff': [
                for (final v in ['owner', 'treasurer', 'auditor'])
                  {'name': v, 'id': v, 'duty': v}
              ],
              'me': role,
              'today': '2026-12-01',
              'rows': [task]
            }),
            200);
      }));
      final sync = LiveSync(client);
      Get.put(ResidentService(client, sync));
      addTearDown(client.dispose);
      addTearDown(sync.dispose);
      addTearDown(() => Get.reset());
      final estate = Estate({
        'role': role == 'owner' ? 'owner' : 'resident',
        'duty': role,
        'residential_id': 'e'
      }, []);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Builder(
                  builder: (ctx) => TextButton(
                      onPressed: () => openAttention(ctx, estate,
                          {'topic': 'finance', 'section': 'follow:t'}),
                      child: const Text('Buka'))))));
      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();
      expect(find.text('Rincian tugas'), findsOneWidget);
      expect(find.text('Rina (nonaktif)'), findsOneWidget);
      expect(find.text('Atur penugasan'),
          role == 'auditor' ? findsNothing : findsOneWidget);
      expect(find.text('Catat pengembalian'), findsNothing);
      expect(find.text('Setujui pengembalian'),
          role == 'treasurer' ? findsOneWidget : findsNothing);
      if (role == 'treasurer') {
        await tester.tap(find.text('Setujui pengembalian'));
        await tester.pumpAndSettle();
        await tester.enterText(
            find.byType(TextFormField).first, 'Dokumen cocok');
        await tester.ensureVisible(find.text('Konfirmasi'));
        await tester.tap(find.text('Konfirmasi'));
        await tester.pumpAndSettle();
        expect(sent.single, {
          'action': 'approve',
          'version': 2,
          'stamp': 'a1',
          'id': 't',
          'note': 'Dokumen cocok'
        });
        expect(find.text('Catat pengembalian'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
