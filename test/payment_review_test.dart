import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/community_service.dart';
import 'package:perumahan/app/data/resident_service.dart';
import 'memory_vault.dart';

void main() {
  test(
      'Pembayaran memakai versi bukti, memblokir iuran sendiri dan mendukung bukti JPEG',
      () async {
    var reviews = 0;
    final api =
        GoClient(Uri.parse('https://test.invalid/api/v1'), MemoryVault(),
            httpClient: MockClient((r) async {
      if (r.url.path.endsWith('/login')) {
        return http.Response(
            '{"user":{"id":"me"},"access_token":"tok","expires_at":"2099-01-01T00:00:00Z"}',
            200);
      }
      if (r.url.path.endsWith('/proof')) {
        return http.Response.bytes([255, 216, 255, 217], 200,
            headers: {'content-type': 'image/jpeg'});
      }
      expect(r.url.path, '/api/v1/residentials/E/management/dues/D/review');
      expect(jsonDecode(r.body),
          {'submitted_at': 'when', 'approve': false, 'reason': 'Tidak cocok'});
      reviews++;
      return http.Response('{}', 200);
    }));
    final sync = LiveSync(api);
    addTearDown(() async {
      await sync.dispose();
      await api.dispose();
    });
    await api.login(email: 'a@b.test', password: 'local');
    final service = ResidentService(api, sync);
    final row = <String, dynamic>{
      'id': 'D',
      'user_id': 'me',
      'due_confirmations': {'created_at': 'when'}
    };
    await expectLater(
        service.reviewPayment('E', row, true, ''), throwsA(isA<ApiError>()));
    row['user_id'] = 'other';
    await service.reviewPayment('E', row, false, 'Tidak cocok');
    expect(reviews, 1);
    expect(await api.request('GET', '/residentials/E/dues/D/proof'),
        [255, 216, 255, 217]);
  });
}
