import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/account_security.dart';
import 'package:perumahan/app/data/resident_service.dart';
import 'package:perumahan/app/data/community_service.dart';
import 'package:perumahan/app/data/outbox.dart';

import 'memory_vault.dart';

void main() {
  final exe = Platform.environment['GO_TEST_BINARY'];
  test(
    'Flutter dan Go menyinkronkan kas, pesan, status baca, antrean dan sesi',
    () async {
      final dir = await Directory.systemTemp.createTemp('perumahan_test_');
      final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final host = '127.0.0.1:${socket.port}';
      await socket.close();
      final server = await Process.start(
        exe!,
        ['-demo'],
        workingDirectory: dir.path,
        includeParentEnvironment: false,
        environment: {
          'LISTEN_ADDR': host,
          'DB_PATH': 'data/test.db',
          'WEB_ORIGIN': 'http://$host',
          'WEB_DIR': 'static',
        },
      );
      final vault = MemoryVault();
      final base = Uri.parse('http://$host/api/v1');
      final app = GoClient(base, vault);
      final web = GoClient(base, MemoryVault());
      final offline = GoClient(
        base,
        vault,
        httpClient: MockClient((r) async {
          throw http.ClientException('offline');
        }),
      );
      final restored = GoClient(base, vault);
      final first = LiveSync(app);
      final resumed = LiveSync(restored);
      addTearDown(() async {
        await first.dispose();
        await resumed.dispose();
        for (final api in [app, web, offline, restored]) {
          await api.dispose();
        }
        server.kill();
        await server.exitCode.timeout(const Duration(seconds: 10));
        await dir.delete(recursive: true);
      });
      for (int i = 0; i < 100; i++) {
        try {
          await app.get('/health');
          break;
        } on Offline {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      }
      const email = 'owner@example.test';
      const password = 'pass-test-123';
      await app.post('/auth/register', {
        'email': email,
        'password': password,
        'full_name': 'Pengelola',
      });
      final mail = await File(
        Directory('${dir.path}/data/outbox').listSync().single.path,
      ).readAsString();
      final code = RegExp(r'code=([0-9a-f]{64})').firstMatch(mail)!.group(1)!;
      await app.post('/auth/verify', {'code': code});
      await app.login(email: email, password: password);
      await web.login(email: email, password: password);
      final spare = GoClient(base, MemoryVault());
      addTearDown(spare.dispose);
      await spare.login(email: email, password: password);
      final mobileSecurity = AccountSecurity(app);
      final spareSecurity = AccountSecurity(spare);
      final spareDevice = (await spareSecurity.devices()).singleWhere(
        (item) => item['current'] == true,
      );
      final String spareId = spareDevice['id'];
      await mobileSecurity.rename(spareId, 'Ponsel cadangan');
      expect(
        (await spareSecurity.devices()).first['nickname'],
        'Ponsel cadangan',
      );
      await spareSecurity.setCategory('dues', false);
      expect((await mobileSecurity.preferences())['dues'], isFalse);
      await mobileSecurity.revoke(spareId);
      await expectLater(spareSecurity.devices(), throwsA(isA<ApiError>()));
      expect(spare.signedIn, isFalse);
      expect((await mobileSecurity.devices()), hasLength(2));
      final activity = await mobileSecurity.activity(0);
      expect(activity['items'].first['action'], 'Mengeluarkan perangkat lain');

      final String estate = (await web.post('/residentials', {
        'name': 'Perumahan Uji',
        'address': 'Jalan Melati',
        'phone': '021',
      }))['id'];
      final service = ResidentService(app, first);
      expect((await service.account()).estates.single.id, estate);
      final path = estatePath(estate);
      Future<Changes> waitFor(LiveSync sync, String topic) => sync.updates
          .firstWhere(
            (update) => update.events.any((event) => event['topic'] == topic),
          )
          .timeout(const Duration(seconds: 8));
      final ready = first.updates.first;
      first.start();
      expect((await ready.timeout(const Duration(seconds: 8))).reset, isTrue);
      final finance = waitFor(first, 'finance');
      await web.post('$path/management/finance/entries', {
        'id': '1538de5567305fb3bfb405d17b15fc48',
        'kind': 'income',
        'day': '2024-01-12',
        'category': 'Donasi',
        'description': 'Catatan pengelola',
        'amount': 65000,
      });
      final change = await finance;
      expect(change.affects('finance', estate), isTrue);
      expect(change.events.toString(), isNot(contains('Catatan pengelola')));
      final report = await app.get('$path/finance?period=2024-01');
      expect(report['balance'], 65000);
      expect(report['closing'], 65000);
      expect(await service.unread(estate), 0);
      final update = waitFor(first, 'bulletins');
      await web.post('$path/management/announcements', {
        'title': 'Hari Minggu',
        'body': 'Kerja bakti',
      });
      final event = (await update).events.single;
      expect(event['message'], 'Pengumuman baru');
      expect(
        (await service.bulletins(estate, 'pengumuman')).single['body'],
        'Kerja bakti',
      );
      expect(await service.unread(estate), 1);
      final read = waitFor(first, 'inbox');
      await service.markRead(estate, event['id']);
      await read;
      expect(await service.unread(estate), 0);
      final receiver = await app.post('/push/device', {'platform': 'android'});
      expect(receiver['secret'], startsWith('push_'));
      expect((await app.get('/push/device'))['platform'], 'android');
      await first.dispose();

      await offline.restore();
      final payload = {
        'id': 'report-1',
        'category': 'Keamanan',
        'title': 'Gerbang',
        'description': 'Macet',
        'location': 'Depan',
      };
      final queue = Outbox(offline);
      for (int i = 0; i < 2; i++) {
        expect(await queue.send(estate, 'reports', payload), isFalse);
      }
      expect(queue.pending.value, 1);
      await web.post('$path/management/announcements', {
        'title': 'Sore',
        'body': 'Rapat',
      });
      // The main stream is closed. Read only the receiver's new, generic alert.
      final client = http.Client();
      addTearDown(client.close);
      final request = http.Request('GET', app.url('/push/events'))
        ..headers['Authorization'] = 'Bearer ${receiver['secret']}'
        ..headers['Last-Event-ID'] = receiver['cursor'].toString();
      final response = await client.send(request);
      expect(response.statusCode, 200);
      final frame = await response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .firstWhere((line) => line.startsWith('data: '))
          .timeout(const Duration(seconds: 8));
      final notice = jsonDecode(frame.substring(6))['events'].single;
      expect(notice['message'], 'Pengumuman baru');
      expect(notice['estate_id'], isEmpty);
      expect(frame, isNot(contains('Rapat')));
      await restored.restore();
      expect(restored.signedIn, isTrue);
      final replay = waitFor(resumed, 'bulletins');
      final delivered = waitFor(resumed, 'reports');
      resumed.start();
      final batch = await replay;
      expect(
        batch.events.where((e) => e['topic'] == 'bulletins').single['id'],
        greaterThan(event['id']),
      );
      await delivered;
      await resumed.retryPending();
      expect(await resumed.outbox.list(), isEmpty);
      expect(
        (await web.rows('$path/management/reports')).single['title'],
        'Gerbang',
      );
      await web.request('PUT', '$path/management/reports/report-1', {
        'status': 'Diproses',
      });
      expect((await service.reports(estate)).single['status'], 'Diproses');
      await web.changePassword(password, 'pass-test-456');
      await expectLater(restored.get('/me/access'), throwsA(isA<ApiError>()));
      expect(restored.signedIn, isFalse);
      final revoked = await client.get(
        app.url('/push/events'),
        headers: {'Authorization': 'Bearer ${receiver['secret']}'},
      ).timeout(const Duration(seconds: 8));
      expect(revoked.statusCode, 401);
    },
    skip: exe == null
        ? 'Tetapkan GO_TEST_BINARY dengan path absolut binary Go.'
        : false,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
