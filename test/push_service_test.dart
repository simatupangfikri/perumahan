import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/go_client.dart';
import 'package:perumahan/app/data/push_service.dart';

import 'memory_vault.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const base = 'https://example.test/api/v1';
  const secret = 'push_credential';
  late GoClient api;
  late PushService push;
  late List<MethodCall> calls;
  late List<http.Request> requests;
  late bool available;
  late bool accepted;
  late String platform;
  late String token;

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    available = true;
    accepted = true;
    calls = [];
    requests = [];
    platform = '';
    token = 'apple-device';
    messenger.setMockMethodCallHandler(PushService.native, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'available':
          return available;
        case 'pair':
          return accepted;
        case 'registerApple':
          return token;
        case 'unpair':
          return true;
        default:
          throw UnsupportedError(call.method);
      }
    });
    api = GoClient(
      Uri.parse(base),
      MemoryVault(),
      httpClient: MockClient((r) async {
        if (r.url.path.endsWith('/auth/login')) {
          return http.Response(
            jsonEncode({
              'user': {'id': 'user1'},
              'access_token': 'login-token',
              'expires_at': '2099-01-01T00:00:00Z',
            }),
            200,
          );
        }
        requests.add(r);
        expect(r.url.toString(), '$base/push/device');
        expect(r.headers['Authorization'], 'Bearer login-token');
        if (r.method == 'POST') platform = jsonDecode(r.body)['platform'];
        if (r.method == 'DELETE') platform = '';
        return http.Response(
          jsonEncode({
            'platform': platform,
            'cursor': 19,
            if (r.method == 'POST' && platform == 'android') 'secret': secret,
          }),
          200,
        );
      }),
    );
    await api.login(email: 'user@example.test', password: 'demo');
    push = PushService(api);
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(PushService.native, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('Android memberikan kredensial terpisah dan memulihkan pendaftaran tanpa rotasi', () async {
    await push.setEnabled(true);
    expect(push.enabled.value, isTrue);
    expect(calls.map((c) => c.method), ['available', 'pair']);
    expect(calls.last.arguments, {
      'base': base,
      'secret': secret,
      'cursor': 19,
    });
    expect(jsonDecode(requests.single.body), {'platform': 'android'});
    final resumed = PushService(api);
    await resumed.restore();
    expect(resumed.enabled.value, isTrue);
    expect(requests.map((r) => r.method), ['POST', 'GET']);
    expect(calls.length, 2);
    await resumed.setEnabled(false);
    expect(resumed.enabled.value, isFalse);
    expect(requests.last.method, 'DELETE');
    expect(calls.last.method, 'unpair');
    await resumed.restore();
    expect(requests.length, 3);
  });

  test('Tanpa penerima tidak ada pendaftaran, penolakan menghapus pendaftaran baru', () async {
    available = false;
    await push.setEnabled(true);
    expect(requests, isEmpty);
    expect(push.error.value, contains('Kabar Perumahan'));
    available = true;
    accepted = false;
    await push.setEnabled(true);
    expect(requests.map((r) => r.method), ['POST', 'DELETE']);
    expect(push.enabled.value, isFalse);
    expect(push.busy.value, isFalse);
    expect(push.error.value, isNotNull);
  });

  test('Pencabutan di server terdeteksi saat membuka aplikasi lagi', () async {
    await push.setEnabled(true);
    platform = '';
    await push.restore();
    expect(push.enabled.value, isFalse);
    expect(await api.vault.read('push_${api.scope}'), isNull);
  });

  test('iOS memperbarui token APNs setelah aplikasi dibuka dan memutus akses saat logout', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await push.setEnabled(true);
    expect(jsonDecode(requests.single.body), {
      'platform': 'ios',
      'device_token': token,
    });
    token = 'rotated';
    await push.restore();
    expect(jsonDecode(requests.last.body)['device_token'], 'rotated');
    expect(calls.map((c) => c.method), ['registerApple', 'registerApple']);
    push.signOut();
    await Future<void>.delayed(Duration.zero);
    expect(calls.last.method, 'unpair');
    expect(push.enabled.value, isFalse);
  });
}
