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
  testWidgets('Serah terima menunggu pilihan, saldo dan konfirmasi',
      (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final saved = <RowData>[];
    final member = {
      'id': 'm',
      'email': 'r@example.test',
      'profiles': {'full_name': 'Rina'},
      'pending': 2,
      'outstanding': 60000,
      'houses': [
        {'id': 'h', 'block': 'A', 'house_number': '1', 'payer_name': 'Rina'}
      ]
    };
    final plan = {
      'resident': 'Rina',
      'revision': 8,
      'version': 'preview-v1',
      'action': 'deactivate',
      'balance': 40000,
      'remaining': 60000,
      'overdue': 40000,
      'upcoming': 0,
      'pending': 20000,
      'spent': 0,
      'homes': [
        {
          'label': 'A / 1',
          'id': 'h',
          'before': 'Rina',
          'after': '',
          'destination': false,
          'choices': [
            {'id': 'anto', 'name': 'Anto'}
          ]
        }
      ],
      'effects': [
        {'label': 'Reservasi mendatang dibatalkan', 'count': 2}
      ],
      'dues': [
        {
          'id': 'd1',
          'title': 'Kebersihan',
          'amount': 40000,
          'unit': 'A / 1',
          'day': '2025-04-01',
          'status': 'overdue'
        },
        {
          'id': 'd2',
          'title': 'Keamanan',
          'amount': 20000,
          'unit': '',
          'day': '2025-04-02',
          'status': 'pending'
        }
      ]
    };
    final client =
        GoClient(Uri.parse('http://localhost:8080/api/v1'), MemoryVault(),
            httpClient: MockClient((r) async {
      if (r.method == 'PUT') {
        saved.add(jsonDecode(r.body) as RowData);
        return http.Response('{}', 200);
      }
      if (r.url.path.endsWith('/m/handover')) {
        expect(r.url.queryParameters['action'], 'deactivate');
        return http.Response(jsonEncode(plan), 200);
      }
      if (r.url.path.endsWith('/m/handovers')) {
        return http.Response(
            jsonEncode({
              'rows': [
                {
                  'id': 1,
                  'actor': 'Pengurus',
                  'action': 'deactivate',
                  'reason': 'Pindah kota',
                  'happened': '2026-01-01T00:00:00Z',
                  'snapshot': {
                    ...plan,
                    'remaining': 20000,
                    'spent': 40000,
                    'follow_up': 'Telepon Rina'
                  }
                }
              ],
              'next': 0
            }),
            200);
      }
      return http.Response(
          jsonEncode({
            'rows': [member],
            'total': 1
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
                    onPressed: () => openHandovers(context, estate),
                    child: const Text('Buka'))))));
    Future<void> choose(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await choose(find.text('Buka'));

    await choose(find.text('Rina'));
    await choose(find.text('Nonaktifkan akses'));
    expect(
        find.textContaining('Reservasi mendatang dibatalkan'), findsOneWidget);
    expect(
        tester
            .widget<CheckboxListTile>(find.byType(CheckboxListTile).at(1))
            .onChanged,
        isNull);
    await choose(find.byType(DropdownButtonFormField<String>));
    await choose(find.text('Anto').last);
    await choose(find.byType(CheckboxListTile).first);
    await tester.enterText(find.byType(TextField).first, 'Pindah kota');
    await tester.enterText(find.byType(TextField).last, 'Telepon Rina');
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
    expect(saved, isEmpty);
    await choose(find.byType(CheckboxListTile).last);
    await choose(find.text('Konfirmasi serah terima'));
    expect(saved.single['redeem_ids'], ['d1']);
    expect(saved.single['replacements'], {'h': 'anto'});
    expect(saved.single['handover_version'], 'preview-v1');
    expect(saved.single['revision'], 8);
    expect(saved.single['follow_up'], 'Telepon Rina');
    if (find.text('Riwayat serah terima').evaluate().isEmpty) {
      await choose(find.text('Rina'));
    }
    await choose(find.text('Riwayat serah terima'));
    await choose(find.text('Nonaktifkan akses'));
    expect(find.textContaining('Telepon Rina'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
