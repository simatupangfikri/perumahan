import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/resident_service.dart';

import 'memory_vault.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  test(
      'SSE terputus, lanjutkan cursor tanpa notifikasi ganda dan berhenti saat sesi berakhir',
      () async {
    const channel = MethodChannel('perumahan/notifications');
    final calls = <MethodCall>[];
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      calls.add(call);
      return true;
    });
    final feeds = <StreamController<List<int>>>[];
    final authHeaders = <String?>[];
    final cursors = <String?>[];
    final api =
        GoClient(Uri.parse('https://example.test/api/v1'), MemoryVault(),
            httpClient: MockClient((_) async => http.Response(
                jsonEncode({
                  'user': {'id': 'one'},
                  'access_token': 'test',
                  'expires_at': '2099-01-01T00:00:00Z'
                }),
                200)),
            streamClient: () => MockClient.streaming((request, _) async {
                  authHeaders.add(request.headers['Authorization']);
                  cursors.add(request.headers['Last-Event-ID']);
                  if (cursors.length == 3) {
                    return http.StreamedResponse(const Stream.empty(), 401);
                  }
                  final feed = StreamController<List<int>>();
                  feeds.add(feed);
                  return http.StreamedResponse(feed.stream, 200);
                }));
    await api.login(email: 'warga@example.test', password: 'demo');
    final sync = LiveSync(api);
    sync.start();
    await Future<void>.delayed(Duration.zero);
    void emit(int id) {
      final frame = utf8.encode('id: $id\ndata: ${jsonEncode({
            'cursor': id,
            'reset': false,
            'events': [
              {
                'id': id,
                'topic': 'reports',
                'estate_id': 'e1',
                'message': 'Laporan · $id'
              }
            ]
          })}\n\n');
      for (final byte in frame) {
        feeds.last.add([byte]);
      }
    }

    expect(authHeaders, ['Bearer test']);
    expect(feeds, hasLength(1));
    emit(1);
    await Future<void>.delayed(Duration.zero);
    expect(sync.connected.value, isTrue);
    expect(calls, isEmpty);
    expect(await sync.toggleAlerts(), isTrue);
    emit(2);
    await Future<void>.delayed(Duration.zero);
    await feeds.last.close();
    await Future<void>.delayed(Duration.zero);
    expect(sync.connected.value, isFalse);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    await Future<void>.delayed(Duration.zero);
    expect(cursors, [null, '2']);
    emit(2);
    emit(3);
    await Future<void>.delayed(Duration.zero);
    expect(
        calls
            .where((call) => call.method == 'show')
            .map((c) => c.arguments['id']),
        [2, 3]);
    await feeds.last.close();
    await Future<void>.delayed(Duration.zero);
    expect(sync.connected.value, isFalse);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    await Future<void>.delayed(Duration.zero);
    expect(cursors, [null, '2', '3']);
    expect(api.signedIn, isFalse);
    sync.signOut();
    await Future<void>.delayed(Duration.zero);
    expect(calls.last.method, 'clear');
    await sync.dispose();
    await api.dispose();
  });
}
