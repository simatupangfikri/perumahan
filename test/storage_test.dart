import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/resident_service.dart';
import 'package:perumahan/app/modules/cctv/views/storage.dart';
import 'memory_vault.dart';

void main() {
  testWidgets('Tinjauan bukti dan penahanan memakai versi klip',
      (tester) async {
    tester.view.physicalSize = const Size(360, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sent = <RowData>[];
    final api =
        GoClient(Uri.parse('http://localhost:8080/api/v1'), MemoryVault(),
            httpClient: MockClient((r) async {
      expect(r.url.path.endsWith('/storage'), isTrue);
      if (r.method == 'POST') {
        sent.add(jsonDecode(r.body));
        return http.Response('{}', 200);
      }
      return http.Response(
          jsonEncode({
            'revision': 2,
            'days': 90,
            'pressure': 'warning',
            'auto': false,
            'last': 0,
            'count': 1,
            'bytes': 3092,
            'ready': 0,
            'now': 4444,
            'soon': 0,
            'holds': 0,
            'reclaimable': 0,
            'protected': 1,
            'log': [],
            'more': false,
            'items': [
              {
                'id': 'c',
                'title': 'Gerbang',
                'name': 'Pos',
                'version': 7,
                'bytes': 3092,
                'start': 1,
                'expires': 2,
                'protection': 'case',
                'reason': ''
              }
            ]
          }),
          200);
    }));
    final sync = LiveSync(api);
    Get.put(ResidentService(api, sync));
    addTearDown(api.dispose);
    addTearDown(sync.dispose);
    addTearDown(() => Get.reset());
    await tester.pumpWidget(MaterialApp(
        home: StorageView(
            estate: Estate({'residential_id': 'e', 'role': 'owner'}, []))));
    await tester.pumpAndSettle();
    expect(find.text('Ruang disk menipis'), findsOneWidget);
    expect(find.text('Kasus aktif'), findsOneWidget);
    expect(find.text('Bersihkan klip'), findsNothing);
    await tester.ensureVisible(find.text('Tahan bukti'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tahan bukti'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Barang bukti');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(sent.single, {
      'action': 'hold',
      'revision': 2,
      'picks': [
        {'id': 'c', 'version': 7}
      ],
      'note': 'Barang bukti'
    });
  });
}
