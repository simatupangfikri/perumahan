import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/resident_service.dart';
import 'package:perumahan/app/data/community_service.dart';
import 'memory_vault.dart';
import 'package:perumahan/app/data/email_link.dart';

void main() {
  test('Tautan email hanya untuk server dan tindakan yang sesuai', () {
    final base = Uri.parse('https://test.example/api/v1');
    final code = 'a' * 64;
    final raw = 'https://test.example/#/verifikasi?code=$code';
    expect(emailCode(raw, base, reset: false), code);
    expect(emailCode('$raw&token=$code', base, reset: false), code);
    final app = 'https://test.example/atur-password/#code=$code';
    expect(emailCode(app, base, reset: true), code);
    for (final wrong in [
      app.replaceFirst('test.example', 'wrong.example'),
      app.replaceFirst('atur-password', 'verifikasi'),
      '$app&code=$code',
      app.replaceFirst('#', '?')
    ]) {
      expect(
          () => emailCode(wrong, base, reset: true), throwsA(isA<ApiError>()));
    }
    expect(() => emailCode(raw, base, reset: true), throwsA(isA<ApiError>()));
    expect(
        () => emailCode(raw.replaceAll('test.example', 'other.example'), base,
            reset: false),
        throwsA(isA<ApiError>()));
  });
  test('Kontak luring dipisah per rumah dan dibersihkan saat keluar', () async {
    final vault = MemoryVault();
    var online = true;
    final api = GoClient(Uri.parse('https://api.example.test/api/v1'), vault,
        httpClient: MockClient((req) async {
      if (req.url.path.endsWith('/login')) {
        return http.Response(
            '{"user":{"id":"r"},"access_token":"token","expires_at":"2099-01-01T00:00:00Z"}',
            200);
      }
      if (!online) throw const Offline();
      return http.Response('[{"title":"Pos","phone":"1234"}]', 200);
    }));
    await api.login(email: 'r@example.test', password: 'password');
    final service = ResidentService(api, LiveSync(api));
    expect((await service.bulletins('a', 'kontak')).single['phone'], '1234');
    online = false;
    expect(
        (await service.bulletins('a', 'kontak')).single['offline'], isNotEmpty);
    await expectLater(
        service.bulletins('b', 'kontak'), throwsA(isA<Offline>()));
    final key = 'contacts_${api.scope}';
    await api.clear();
    expect(await vault.read(key), isNull);
    await api.dispose();
  });

  test(
      'Tantangan dua langkah belum membuat sesi. PDF surat memakai token pemohon.',
      () async {
    final api =
        GoClient(Uri.parse('https://api.example.test/api/v1'), MemoryVault(),
            httpClient: MockClient((r) async {
      if (r.url.path.endsWith('/pdf')) {
        expect(r.headers['Authorization'], 'Bearer mobile');
        return http.Response.bytes([37, 80, 68, 70], 200,
            headers: {'content-type': 'application/pdf'});
      }
      if (jsonDecode(r.body)['otp'] == null) {
        return http.Response('{"requires_otp":true}', 200);
      }
      expect(jsonDecode(r.body)['otp'], '012345');
      return http.Response(
          '{"user":{"id":"me"},"access_token":"mobile","expires_at":"2099-01-01T00:00:00Z"}',
          200);
    }));
    addTearDown(api.dispose);
    await expectLater(api.login(email: 'me@example.test', password: 'password'),
        throwsA(isA<SecondStepRequired>()));
    expect(api.signedIn, false);
    await api.login(
        email: 'me@example.test', password: 'password', otp: '012345');
    expect(api.signedIn, true);
    expect(await api.request('GET', '/residentials/e/letters/id/pdf'),
        [37, 80, 68, 70]);
  });
}
