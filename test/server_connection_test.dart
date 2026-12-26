import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:perumahan/app/data/go_client.dart';
import 'package:perumahan/app/modules/gate/pass.dart';
import 'package:perumahan/app/modules/login/views/server_connection.dart';
import 'package:perumahan/core/config/api_config.dart';
import 'package:perumahan/widgets/qr_reader.dart';

import 'memory_vault.dart';

void main() {
  final original = Uri.parse('http://10.0.2.2:8080/api/v1');
  final target = Uri.parse('http://192.168.1.7:8080/api/v1');

  test('Hanya alamat server uji lokal yang diterima', () {
    for (final host in [
      '10.0.3.2',
      '172.31.255.1',
      'localhost',
      'mac-mini.local',
      '127.0.0.1',
    ]) {
      expect(parseDebugServer('http://$host:8080')?.path, '/api/v1');
    }
    for (final value in [
      'ftp://192.168.0.1:8080',
      'http://10.0.0.1:8787',
      'http://user@10.0.0.1:8080',
      'http://example.com:8080',
      'http://172.32.1.1:8080',
      'http://10.0.0.256:8080',
      'http://010.0.0.1:8080',
      'http://192.168.0.1:99999',
      '$target/auth',
      '$target#token',
      '$target?url=bad',
      'http://10.1.1.1:8080/../api/v1',
    ]) {
      expect(parseDebugServer(value), isNull, reason: value);
    }
  });

  test(
    'Koneksi tanpa kredensial tersimpan terpisah dan kembali ke bawaan',
    () async {
      final vault = MemoryVault();
      final api = GoClient(
        original,
        vault,
        httpClient: MockClient((req) async {
          expect(req.headers.containsKey('Authorization'), isFalse);
          expect(req.followRedirects, isFalse);
          expect(req.url.path, '/api/v1/health');
          return http.Response('{"status":"ok"}', 200);
        }),
      );
      addTearDown(api.dispose);
      await api.selectDebugServer(target);
      expect(api.signedIn, isFalse);
      final second = GoClient(original, vault);
      addTearDown(second.dispose);
      await second.restore();
      expect(second.base, target);
      await api.selectDebugServer(original);
      expect(api.base, original);
      expect(vault.values, isEmpty);
    },
  );

  test('Pengalihan dan sesi aktif tidak boleh mengganti alamat', () async {
    final api = GoClient(
      original,
      MemoryVault(),
      httpClient: MockClient(
        (req) async => req.url.path.endsWith('/health')
            ? http.Response('', 302)
            : http.Response(
                '{"user":{"id":"u"},"access_token":"x","expires_at":"2099-01-01T00:00:00Z"}',
                200,
              ),
      ),
    );
    addTearDown(api.dispose);
    await expectLater(api.selectDebugServer(target), throwsA(isA<ApiError>()));
    await api.login(email: 'test@example.test', password: 'demo');
    await expectLater(api.selectDebugServer(target), throwsA(isA<ApiError>()));
    expect(api.base, original);
  });

  testWidgets('Pengguna harus memilih uji dan simpan sebelum terhubung', (
    tester,
  ) async {
    var calls = 0;
    final api = GoClient(
      original,
      MemoryVault(),
      httpClient: MockClient((req) async {
        calls++;
        return http.Response('{"status":"ok"}', 200);
      }),
    );
    addTearDown(api.dispose);
    await tester.pumpWidget(MaterialApp(home: ServerConnection(client: api)));
    await tester.enterText(find.byType(TextField), target.toString());
    expect(calls, 0);
    await tester.ensureVisible(find.text('Uji dan simpan alamat'));
    await tester.tap(find.text('Uji dan simpan alamat'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tester.tap(find.text('Ganti server'));
    await tester.pumpAndSettle();
    expect(api.base, target);
    expect(calls, 1);
  });

  test('QR PNG 1 bit dibaca sebagai alamat, bukan kode tamu', () {
    final matrix = passMatrix(target.toString());
    final size = (matrix.moduleCount + 8) * 8;
    final image = img.Image(
        width: size, height: size, numChannels: 1, format: img.Format.uint1);
    for (final pixel in image) {
      final x = pixel.x ~/ 8 - 4, y = pixel.y ~/ 8 - 4;
      final dark = x >= 0 &&
          y >= 0 &&
          x < matrix.moduleCount &&
          y < matrix.moduleCount &&
          matrix.isDark(y, x);
      pixel.r = dark ? 0 : 1;
    }
    final bytes = img.encodePng(image);
    expect(decodeQrText(bytes), target.toString());
    expect(decodePass(bytes), isNull);
  });

  final file = Platform.environment['SERVER_QR_PATH'];
  if (file != null) {
    test('QR panel Go dapat dibaca Flutter dan ditolak sebagai QR tamu', () {
      final bytes = File(file).readAsBytesSync();
      expect(parseDebugServer(decodeQrText(bytes) ?? ''), isNotNull);
      expect(decodePass(bytes), isNull);
    });
  }
}
