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
  testWidgets('Jadwal kelompok memerlukan konfirmasi dan versi pratinjau',
      (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var commits = 0;
    final client =
        GoClient(Uri.parse('http://localhost:8080/api/v1'), MemoryVault(),
            httpClient: MockClient((r) async {
      final path = r.url.path;
      if (path.endsWith('/tariffs')) {
        return http.Response(
            jsonEncode([
              {'id': 'one', 'name': 'Reguler', 'amount': 50000, 'houses': 1}
            ]),
            200);
      }
      if (r.method == 'GET') return http.Response('[]', 200);
      final data = jsonDecode(r.body) as RowData;
      expect(data['tariff_id'], 'one');
      expect(data.containsKey('amount'), isFalse);
      if (path.endsWith('/preview')) {
        return http.Response(
            jsonEncode({
              'version': 'v1',
              'schedule': {
                ...data,
                'amount': 50000,
                'tariff_name': 'Reguler',
                'next_issue': '2027-01-01',
                'next_due': '2027-01-10'
              },
              'targets': [
                {'houses': 'A / 1', 'name': 'Rani', 'state': 'ready'}
              ],
              'total': 50000,
              'ready': 1,
              'missing': 0,
              'duplicates': 0
            }),
            200);
      }
      expect(data['version'], 'v1');
      commits++;
      return http.Response('{}', 200);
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
                    onPressed: () => openTariffSchedules(context, estate),
                    child: const Text('Buka'))))));
    Future<void> choose(Finder f) async {
      await tester.ensureVisible(f);
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await choose(find.text('Buka'));
    await choose(find.text('Jadwal kelompok baru'));
    await choose(find.byType(DropdownButtonFormField<String>));
    await choose(find.textContaining('Reguler').last);
    await tester.enterText(find.byType(TextFormField).first, 'Kebersihan');
    await choose(find.text('Lihat pratinjau'));
    expect(commits, 0);
    expect(find.textContaining('Rani'), findsOneWidget);
    await choose(find.text('Simpan jadwal kelompok'));
    expect(commits, 1);
    expect(tester.takeException(), isNull);
  });
}
