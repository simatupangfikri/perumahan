import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:perumahan/app/data/maintenance_service.dart';
import 'package:perumahan/app/data/resident_service.dart';
import 'package:perumahan/app/modules/maintenance/maintenance_view.dart';

import 'memory_vault.dart';

void main() {
  test('Teknisi hanya dapat memulai dan mengirim hasil penugasan', () {
    expect(availableActions({'status': 'open'}, false), ['start']);
    expect(availableActions({'status': 'working'}, false), ['submit']);
    expect(availableActions({'status': 'review'}, false), isEmpty);
    expect(
      availableActions({'status': 'review'}, true),
      containsAll(['complete', 'return', 'cancel']),
    );
    expect(availableActions({'status': 'done'}, true), ['cost']);
    expect(availableActions({'status': 'done'}, false), isEmpty);
  });

  testWidgets('Teknisi mengirim hasil pada layar kecil tanpa akses kas', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 780);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var status = 'open';
    final actions = <RowData>[];
    final client = GoClient(
      Uri.parse('https://example.test/api/v1'),
      MemoryVault(),
      httpClient: MockClient((r) async {
        if (r.method == 'PUT') {
          final body = jsonDecode(r.body) as RowData;
          actions.add(body);
          status = body['action'] == 'start' ? 'working' : 'review';
          return http.Response('{}', 200);
        }
        return http.Response(
          jsonEncode({
            'owner': false,
            'today': '2026-01-01',
            'tickets': [
              {
                'id': 'one',
                'title': 'Periksa lampu',
                'asset_name': 'Lampu',
                'priority': 'Normal',
                'location': 'Taman',
                'number': 1,
                'due': '2026-01-10',
                'status': status,
                'revision': actions.length + 1,
              },
            ],
          }),
          200,
        );
      }),
    );
    final sync = LiveSync(client);
    addTearDown(client.dispose);
    addTearDown(sync.dispose);
    final estate = Estate({'residential_id': 'e', 'role': 'resident'}, []);
    await tester.pumpWidget(
      MaterialApp(
        home: MaintenanceView(
          service: ResidentService(client, sync),
          estate: estate,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Inventaris'), findsNothing);
    expect(find.text('Biaya'), findsNothing);
    Future<void> tap(String s) async {
      final target = find.text(s);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap('Mulai pekerjaan');
    await tap('Konfirmasi');
    await tap('Kirim hasil');
    await tester.enterText(find.byType(TextFormField).first, 'Lampu menyala');
    await tap('Konfirmasi');
    expect(actions.last, {
      'revision': 2,
      'action': 'submit',
      'note': 'Lampu menyala',
    });
    expect(find.textContaining('Perlu diperiksa'), findsOneWidget);
    expect(find.text('Terima hasil'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pengelola memeriksa hasil dan mencatat biaya satu kali', (
    tester,
  ) async {
    RowData? sent;
    final client = GoClient(
      Uri.parse('https://example.test/api/v1'),
      MemoryVault(),
      httpClient: MockClient((r) async {
        if (r.method == 'PUT') {
          expect(sent, isNull);
          sent = jsonDecode(r.body) as RowData;
          return http.Response('{}', 200);
        }
        return http.Response(
          jsonEncode({
            'owner': true,
            'today': '2026-01-08',
            'tickets': [
              {
                'id': 'one',
                'title': 'Periksa lampu',
                'asset_name': 'Lampu',
                'priority': 'Normal',
                'location': 'Taman',
                'number': 1,
                'due': '2026-01-10',
                'status': sent == null ? 'review' : 'done',
                'feedback': 'Lampu berfungsi',
                'revision': 4,
              },
            ],
          }),
          200,
        );
      }),
    );
    final sync = LiveSync(client);
    addTearDown(client.dispose);
    addTearDown(sync.dispose);
    final estate = Estate({'residential_id': 'e', 'role': 'owner'}, []);
    await tester.pumpWidget(
      MaterialApp(
        home: MaintenanceView(
          service: ResidentService(client, sync),
          estate: estate,
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String s) async {
      final target = find.text(s);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    expect(find.textContaining('Lampu berfungsi'), findsOneWidget);
    await tap('Terima hasil');
    await tester.enterText(find.byType(TextFormField).last, '85000');
    await tap('Selesaikan dan simpan');
    expect(sent, {
      'revision': 4,
      'action': 'complete',
      'note': '',
      'amount': 85000,
      'day': '2026-01-08',
      'category': 'Infrastruktur',
    });
    expect(find.text('Tambah biaya'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
