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
  for (final role in ['owner', 'resident', 'treasurer']) {
    testWidgets('Rapat lewat notifikasi untuk $role', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final sent = <RowData>[];
      final editor = role == 'owner', mine = role == 'treasurer';
      final task = <String, dynamic>{
        'id': 't',
        'agenda': 'Rapat RT',
        'day': '2026-12-01',
        'minutes': 'm',
        'title': 'Cat ulang pagar',
        'name': 'Budi',
        'deadline': '2026-12-02',
        'priority': 'normal',
        'version': 4,
        'mine': mine,
        'state': mine ? 'working' : 'waiting',
        'review': !mine,
        if (editor) 'draft': 'Rekening pribadi'
      };
      final api =
          GoClient(Uri.parse('http://localhost:8080/api/v1'), MemoryVault(),
              httpClient: MockClient((r) async {
        if (r.method == 'POST') {
          expect(r.url.path, endsWith('/desk/decisions'));
          sent.add(jsonDecode(r.body) as RowData);
          task.remove('draft');
          task.addAll({
            'version': 5,
            'state': editor ? 'done' : 'waiting',
            'review': !editor,
            if (editor) ...{
              'publisher': 'Ana',
              'published': 1800000000,
              'result': sent.single['note']
            }
          });
          return http.Response('{}', 200);
        }
        expect(r.url.queryParameters['section'], 'meeting');
        return http.Response(
            jsonEncode({
              'sections': [
                {'key': 'meeting', 'label': 'Rapat'}
              ],
              'forms': [],
              'items': [],
              'decisions': [task],
              'editor': editor,
              'today': '2026-12-03'
            }),
            200);
      }));
      final sync = LiveSync(api);
      Get.put(ResidentService(api, sync));
      addTearDown(api.dispose);
      addTearDown(sync.dispose);
      addTearDown(() => Get.reset());
      final estate = Estate(
          {'role': editor ? 'owner' : 'resident', 'residential_id': 'e'}, []);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Builder(
                  builder: (ctx) => TextButton(
                      onPressed: () => openAttention(ctx, estate,
                          {'topic': 'desk', 'section': 'meeting:t'}),
                      child: const Text('Buka'))))));
      Future<void> hit(String text) async {
        await tester.ensureVisible(find.text(text));
        await tester.pumpAndSettle();
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
      }

      await hit('Buka');
      expect(find.text('Cat ulang pagar'), findsOneWidget);
      expect(find.text('Riwayat tugas'),
          editor || mine ? findsOneWidget : findsNothing);
      expect(
          find.text('Terbitkan hasil'), editor ? findsOneWidget : findsNothing);
      expect(find.text('Ajukan hasil'), mine ? findsOneWidget : findsNothing);
      if (editor || mine) {
        await hit(editor ? 'Terbitkan hasil' : 'Ajukan hasil');
        final field = find.byType(TextFormField).last;
        expect(tester.widget<TextFormField>(field).controller?.text ?? '',
            isEmpty);
        await tester.enterText(field, 'Pagar selesai');
        await hit(editor ? 'Terbitkan di notulen' : 'Simpan');
        expect(sent.single, {
          'id': 't',
          'version': 4,
          'action': editor ? 'finish' : 'report',
          'note': 'Pagar selesai'
        });
        expect(find.text(editor ? 'Buka kembali' : 'Ajukan hasil'),
            editor ? findsOneWidget : findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
