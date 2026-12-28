import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/resident_service.dart';
import 'package:perumahan/app/modules/gate/cases.dart';
import 'memory_vault.dart';

void main() {
  for (final staff in [false, true]) {
    testWidgets('Kasus keamanan · akses petugas $staff', (tester) async {
      tester.view.physicalSize = const Size(355, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final sent = <RowData>[];
      final api =
          GoClient(Uri.parse('http://localhost:8080/api/v1'), MemoryVault(),
              httpClient: MockClient((r) async {
        final item = {
          'id': 'k',
          'number': 1,
          'title': staff ? 'Pemeriksaan' : 'Kasus keamanan #1',
          'state': 'open',
          'updated': 123,
          if (staff) ...{
            'mine': true,
            'version': 3,
            'officer': 'Petugas',
            'priority': 'high',
            'due': 2100000000
          }
        };
        if (r.method == 'POST') {
          sent.add(jsonDecode(r.body));
          return http.Response(jsonEncode(item), 200);
        }
        final common = {'manager': false, 'staff': staff};
        return http.Response(
            jsonEncode(r.url.path.endsWith('/cases/k')
                ? {
                    ...common,
                    ...item,
                    'sources': [],
                    'events': [
                      {
                        'action': staff ? 'create' : 'open',
                        'note': 'Tim disiapkan',
                        'stamp': 123
                      }
                    ]
                  }
                : {
                    ...common,
                    'items': [item],
                    'more': false,
                    'crew': []
                  }),
            200);
      }));
      final sync = LiveSync(api);
      Get.put(ResidentService(api, sync));
      addTearDown(api.dispose);
      addTearDown(sync.dispose);
      addTearDown(() => Get.reset());
      await tester.pumpWidget(MaterialApp(
          home: CasesScreen(
              estate: Estate({
        'residential_id': 'e',
        'role': staff ? 'security' : 'resident'
      }, []))));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buka kasus'));
      await tester.pumpAndSettle();
      expect(find.text('Tim disiapkan'), findsOneWidget);
      expect(find.text('Tambah sumber'), findsNothing);
      expect(
          find.text('Mulai penanganan'), staff ? findsOneWidget : findsNothing);
      if (staff) {
        await tester.tap(find.text('Mulai penanganan'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();
        expect(sent.single,
            {'id': 'k', 'version': 3, 'action': 'start', 'note': ''});
      }
    });
  }
}
