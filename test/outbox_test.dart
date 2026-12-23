import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/go_client.dart';
import 'package:perumahan/app/data/outbox.dart';

import 'memory_vault.dart';

void main() {
  test(
      'Antrean terpisah per akun dan server, hanya mengirim ulang operasi aman',
      () async {
    final vault = MemoryVault();
    final sent = <String>[];
    var offline = true;
    GoClient create(String host) => GoClient(Uri.parse(host), vault,
            httpClient: MockClient((request) async {
          final body = jsonDecode(request.body);
          if (request.url.path.endsWith('login')) {
            return http.Response(
                jsonEncode({
                  'access_token': 'token-${body['email']}',
                  'user': {'id': body['email']},
                  'expires_at': '2099-01-01T00:00:00Z'
                }),
                200);
          }
          if (offline) throw http.ClientException('offline');
          if (body['id'] == 'denied') {
            return http.Response('{"error":"Akses dicabut."}', 403);
          }
          sent.add('${request.headers['Authorization']} ${request.url.path}');
          return http.Response('{}', 200);
        }));
    final api = create('https://a.test/api/v1');
    final other = create('https://b.test/api/v1');
    addTearDown(api.dispose);
    addTearDown(other.dispose);
    await api.login(email: 'first', password: 'secret');
    final box = Outbox(api);
    for (final topic in ['posts', 'visits', 'reports']) {
      expect(await box.send('estate', topic, {'id': topic}), isFalse);
    }
    await box.send('estate', 'posts', {'id': 'denied'});
    await expectLater(
        box.send('estate', 'dues', {'id': 'money'}), throwsArgumentError);
    await expectLater(
        box.send('estate', 'slots', {'id': 'booking'}), throwsArgumentError);
    expect(box.pending.value, 4);
    offline = false;
    await api.clear();
    await api.login(email: 'second', password: 'secret');
    await box.flush();
    expect(await box.list(), isEmpty);
    await other.login(email: 'first', password: 'secret');
    await Outbox(other).flush();
    expect(sent, isEmpty);
    await api.clear();
    await api.login(email: 'first', password: 'secret');
    await Future.wait([box.flush(), box.flush()]);
    expect(sent, [
      for (final t in ['posts', 'visits', 'reports'])
        'Bearer token-first /api/v1/residentials/estate/$t'
    ]);
    expect(box.problem.value, 'Akses dicabut.');
    expect(box.pending.value, 1);
    await box.remove('denied');
    expect(await box.list(), isEmpty);
  });
}
