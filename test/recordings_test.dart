import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/resident_service.dart';
import 'package:perumahan/app/modules/cctv/views/recordings.dart';
import 'memory_vault.dart';

Estate estate(String role, [String duty = '']) =>
    Estate({'residential_id': 'e', 'role': role, 'duty': duty}, []);

void main() {
  test('Akses rekaman hanya untuk pengelola dan koordinator keamanan', () {
    expect(canReviewVideo(estate('owner')), isTrue);
    expect(canReviewVideo(estate('security', 'coordinator')), isTrue);
    expect(canReviewVideo(estate('resident', 'coordinator')), isFalse);
    expect(canReviewVideo(estate('security')), isFalse);
  });
  testWidgets('Penelusuran dari SOS, pemutaran privat dan arsip koordinator',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const channel = MethodChannel('perumahan/documents');
    final messenger = tester.binding.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (c) async {
      calls.add(c);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final sent = <RowData>[];
    final api =
        GoClient(Uri.parse('http://localhost:8080/api/v1'), MemoryVault(),
            httpClient: MockClient((r) async {
      if (r.url.path.endsWith('/history')) {
        expect(r.url.queryParameters['source'], 'sos:s');
        expect(r.url.queryParameters['kind'], 'incidents');
        return http.Response(
            jsonEncode({
              'total': 1,
              'pending': 1,
              'next': '',
              'items': [
                {
                  'id': 'ev',
                  'name': 'Kamera utama',
                  'author': 'Pengelola',
                  'title': 'Lampu gerbang',
                  'version': 2,
                  'start': 1700000011,
                  'end': 1700000061,
                  'source': 'sos:s',
                  'origin': 'frigate',
                  'note': 'Pemeriksaan',
                  'removed': 0,
                  'closed': 0,
                  'result': ''
                }
              ],
            }),
            200);
      }
      expect(r.url.path, endsWith('/residentials/e/recordings'));
      if (r.method == 'POST') {
        final content = jsonDecode(r.body) as RowData;
        sent.add(content);
        if (content['action'] == 'search') {
          return http.Response('[{"start":1700000011,"end":1700000061}]', 200);
        }
        return http.Response.bytes([1, 2, 3], 200,
            headers: {'content-type': 'video/mp4'});
      }
      return http.Response(
          jsonEncode({
            'now': 1700000500,
            'owner': false,
            'cameras': [
              {
                'id': 'a',
                'name': 'Pos Barat',
                'location': 'Gerbang',
                'nvr': true
              }
            ],
            'sources': [
              {
                'id': 'sos:s',
                'label': 'SOS',
                'location': 'Pos Barat',
                'at': 1700000100
              }
            ],
            'audit': []
          }),
          200);
    }));
    final sync = LiveSync(api);
    Get.put(ResidentService(api, sync));
    addTearDown(api.dispose);
    addTearDown(sync.dispose);
    addTearDown(() => Get.reset());
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: VideoButton(
                estate: estate('security', 'coordinator'), source: 'sos:s'))));
    Future<void> tap(String name) async {
      final f = find.text(name).last;
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap('Rekaman CCTV');
    expect(find.text('Riwayat akses'), findsNothing);
    await tap('Cari di Frigate');
    expect(sent.first['start'], 1699999800);
    expect(sent.first['source'], 'sos:s');
    expect(sent.first['camera'], 'a');
    await tap('Putar');
    expect(sent.last['action'], 'play');
    expect(calls.single.method, 'playClip');
    expect(calls.single.arguments, [1, 2, 3]);
    await tap('Arsip kejadian');
    await tap('Putar arsip');
    expect(sent.last, {'action': 'open', 'id': 'ev', 'version': 2});
    expect(calls.length, 2);
    expect(find.text('Ubah tautan'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
