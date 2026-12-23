import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/account_security.dart';
import 'package:perumahan/app/data/go_client.dart';
import 'package:perumahan/widgets/account_security_view.dart';
import 'memory_vault.dart';

void main() {
  testWidgets(
      'Perangkat, konfirmasi logout, audit dan pilihan notifikasi di layar kecil',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    bool revoked = false;
    bool dues = true;
    final client =
        GoClient(Uri.parse('https://example.test/api/v1'), MemoryVault(),
            httpClient: MockClient((request) async {
      final path = request.url.path;
      Object body = {};
      if (path.endsWith('/login')) {
        expect(request.headers['X-Device-Platform'], 'android');
        body = {
          'access_token': 'login-secret',
          'user': {'id': 'owner'},
          'expires_at': '2099-01-01T00:00:00Z'
        };
      } else {
        expect(request.headers['Authorization'], 'Bearer login-secret');
        if (path.endsWith('/devices')) {
          const times = {
            'created': 10000000,
            'last_seen': 10000300,
            'expires': 10000900,
            'push': ''
          };
          body = [
            {...times, 'id': 'self', 'label': 'Android', 'current': true},
            if (!revoked)
              {...times, 'id': 'peer', 'label': 'Safari', 'current': false}
          ];
        } else if (path.endsWith('/devices/peer')) {
          expect(request.method, 'DELETE');
          revoked = true;
        } else if (path.endsWith('/activity')) {
          body = {
            'items': [
              {
                'at': 10000000,
                'action': 'Masuk',
                'device': 'Android',
                'estate': '',
                'failed': false
              }
            ],
            'next': 0
          };
        } else if (path.endsWith('/notifications')) {
          body = {
            'dues': dues,
            'posts': true,
            'reports': true,
            'visits': true,
            'bulletins': true
          };
        } else if (path.endsWith('/notifications/dues')) {
          expect(request.method, 'PUT');
          dues = jsonDecode(request.body)['enabled'];
        } else {
          fail('Jalur tak dikenal $path');
        }
      }
      return http.Response(jsonEncode(body), 200);
    }));
    addTearDown(client.dispose);
    await client.login(email: 'example@example.test', password: 'contoh');
    await tester.pumpWidget(
        MaterialApp(home: AccountSecurityView(api: AccountSecurity(client))));
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    expect(find.textContaining('Perangkat ini'), findsOneWidget);
    await tap('Akhiri sesi');
    await tap('Batal');
    expect(revoked, isFalse);
    await tap('Akhiri sesi');
    await tap('Akhiri sesi');
    expect(revoked, isTrue);
    expect(find.text('Safari'), findsNothing);
    await tap('Aktivitas');
    expect(find.text('Masuk'), findsOneWidget);
    await tap('Notifikasi');
    await tap('Iuran warga');
    expect(dues, isFalse);
    expect(client.signedIn, isTrue);
    expect(tester.takeException(), isNull);
  });
}
