import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/resident_service.dart';
import 'package:perumahan/widgets/archive_history.dart';
import 'memory_vault.dart';

void main() {
  testWidgets(
      'Filter dan halaman mengikuti respons server, Excel mencakup seluruh hasil',
      (tester) async {
    const channel = MethodChannel('perumahan/documents');
    final messenger = tester.binding.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (c) async {
      calls.add(c);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final requests = <Uri>[];
    final api =
        GoClient(Uri.parse('http://localhost:8080/api/v1'), MemoryVault(),
            httpClient: MockClient((r) async {
      requests.add(r.url);
      if (r.url.path.endsWith('history.xlsx')) {
        return http.Response.bytes([80, 75, 1], 200,
            headers: {
              'content-type':
                  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
            });
      }
      final more = r.url.queryParameters['cursor'] == 'page2';
      return http.Response(
          jsonEncode({
            'items': [
              {'title': more ? 'Lama' : 'Baru'}
            ],
            'total': 2,
            'next': more ? '' : 'page2'
          }),
          200);
    }));
    addTearDown(api.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: ArchiveHistory(
                    api: api,
                    estate: 'e',
                    kind: 'desk',
                    section: 'parcel',
                    sections: const {'parcel': 'Paket'},
                    render: (r) => Text(r['title']))))));
    await tester.pumpAndSettle();
    Future<void> tap(String title) async {
      final f = find.text(title);
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    expect(find.text('Baru'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'B 12 & pos');
    await tap('Terapkan filter');
    expect(requests.last.queryParameters['q'], 'B 12 & pos');
    await tap('Berikutnya');
    expect(find.text('Lama'), findsOneWidget);
    expect(requests.last.queryParameters['cursor'], 'page2');
    await tap('Ekspor Excel');
    expect(requests.last.queryParameters.containsKey('cursor'), isFalse);
    expect(requests.last.queryParameters['section'], 'parcel');
    expect(requests.last.queryParameters['q'], 'B 12 & pos');
    expect(calls.single.method, 'saveHistory');
    expect(calls.single.arguments['bytes'], [80, 75, 1]);
    await tap('Sebelumnya');
    expect(find.text('Baru'), findsOneWidget);
    await tap('Hapus filter');
    expect(requests.last.queryParameters.containsKey('q'), isFalse);
    expect(tester.takeException(), isNull);
  });
}
