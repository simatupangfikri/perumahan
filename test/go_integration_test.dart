import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/account_security.dart';
import 'package:perumahan/app/data/resident_service.dart';
import 'package:perumahan/app/data/community_service.dart';
import 'package:perumahan/app/data/complaint_service.dart';
import 'package:perumahan/app/data/outbox.dart';
import 'package:perumahan/app/data/gate_service.dart';
import 'package:perumahan/app/data/maintenance_service.dart';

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
      // Use both owner sessions against the temporary API before starting SSE.
      final schedulePath = '$path/management/dues/schedules';
      final future = DateTime.now().toUtc().add(const Duration(days: 62));
      final draft = <String, dynamic>{
        'title': 'Iuran lingkungan',
        'amount': 20000,
        'per_house': true,
        'issue_day': 2,
        'due_day': 28,
        'start_month': future.toIso8601String().substring(0, 7),
        'active': true,
        'remind': true,
      };
      final planned = await app.post('$schedulePath/preview', draft);
      expect(planned['immediate'], isFalse);
      expect(planned['total'], 0);
      final commit = {...draft, 'version': planned['version']};
      final newSchedule = await app.post(schedulePath, commit);
      expect((await web.rows(schedulePath)).single['id'], newSchedule['id']);
      await expectLater(web.post(schedulePath, commit),
          throwsA(isA<ApiError>().having((e) => e.status, 'status', 409)));
      final scheduleHistory =
          await app.get('$schedulePath/${newSchedule["id"]}/history?page=1');
      expect(scheduleHistory['items'], isEmpty);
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
      final gate = GateService(service, estate);
      final live = waitFor(first, 'emergencies');
      await gate.raise('Medis', 'Taman selatan');
      expect((await live).events.toString(), isNot(contains('Taman selatan')));
      final alert = (await gate.rows('emergencies?active=1')).single;
      expect(alert['location'], 'Taman selatan');
      expect((await service.priorities(estate)).first['kind'], 'sos');
      await gate.update(
        'emergencies',
        alert['id'],
        'cancel',
        note: 'Simulasi selesai',
      );
      expect(await gate.rows('emergencies?active=1'), isEmpty);
      expect(await service.priorities(estate), isEmpty);
      final casePath = '$path/cases';
      final crew = (await app.get(casePath))['crew'] as List;
      final caseSync = waitFor(first, 'shifts');
      final created = await web.post(casePath, {
        'action': 'create',
        'title': 'Simulasi bantuan',
        'ref': "sos:${alert['id']}",
        'assignee': crew.single['key'],
        'priority': 'high',
        'due': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
      });
      final caseID = created['id'];
      expect(
          (await caseSync)
              .events
              .any((event) => event['section'] == 'case:$caseID'),
          isTrue);
      expect((await service.priorities(estate)).single['kind'], 'case_open');
      final opened = await app.get('$casePath/$caseID');
      expect(opened['mine'], isTrue);
      expect((opened['sources'] as List).single['location'], 'Taman selatan');
      var current = opened;
      for (final action in ['start', 'submit', 'close']) {
        current = await (action == 'close' ? web : app).post(casePath, {
          'id': caseID,
          'version': current['version'],
          'action': action,
          'note': 'Simulasi $action',
        });
      }
      final done = await app.get('$casePath/$caseID');
      expect(done['state'], 'closed');
      expect((done['events'] as List).map((item) => item['action']),
          ['create', 'start', 'submit', 'close']);
      expect(await service.priorities(estate), isEmpty);
      final vehicle = await gate.create('vehicles', {
        'plate': 'B 123 XX',
        'vehicle_type': 'Motor',
        'description': 'Merah',
      });
      await gate.update('vehicles', vehicle['id'], 'in');
      expect((await gate.rows('vehicles')).single['last'], 'in');
      final date = DateTime.now()
          .toUtc()
          .add(const Duration(hours: 7))
          .toIso8601String()
          .substring(0, 10);
      await service.addVisit('tamuuji', estate, [
        'Tamu',
        'Z 4',
        date,
        'B 234 AA',
        'Mobil',
      ]);
      await gate.update('visits', 'tamuuji', 'approve');
      final String pass = (await gate.rows('visits')).single['code'];
      expect((await gate.check(pass))['plate'], 'B234AA');
      await gate.update('visits', 'tamuuji', 'arrival', code: pass);
      await expectLater(gate.check(pass), throwsA(isA<ApiError>()));
      await gate.update('visits', 'tamuuji', 'departure');
      expect((await gate.rows('visits')).single['status'], 'departed');
      await service.markRead(
        estate,
        (await service.notifications(estate)).first['id'],
      );
      final catalog = await web.post('$path/management/facilities', {
        'name': 'Aula',
        'location': 'Taman',
        'capacity': 30,
        'approval': true,
        'active': true,
      });
      expect((await service.facilities(estate)).single['name'], 'Aula');
      final start = DateTime.now().toUtc().add(const Duration(days: 2));
      final publishSlots = waitFor(first, 'slots');
      await web.post('$path/management/slots', {
        'facility_id': catalog['id'],
        'starts_at': start.toIso8601String(),
        'ends_at': start.add(const Duration(hours: 2)).toIso8601String(),
        'weeks': 2,
      });
      await publishSlots;
      final slots = await service.slots(estate);
      expect(slots, hasLength(2));
      expect(slots.first['capacity'], 30);
      final String slotID = slots.first['slot_id'];
      final newBooking = waitFor(first, 'reservations');
      await service.bookSlot(estate, slotID);
      await newBooking;
      final reservation = (await service.reservations(estate)).single;
      expect(reservation['status'], 'pending');
      expect((await service.priorities(estate)).first['topic'], 'reservations');
      await service.reviewReservation(
        estate,
        reservation['id'],
        'approved',
        '',
      );
      expect((await service.slots(estate)).first['status'], 'approved');
      await service.cancelBooking(estate, slotID);
      expect(
        (await service.reservations(estate)).single['status'],
        'cancelled',
      );
      expect((await service.slots(estate)).first['booked'], false);
      final cameraUpdate = waitFor(first, 'cameras');
      await web.post('$path/management/cameras', {
        'name': 'Kamera A',
        'location': 'Pos',
        'is_online': true,
        'audience': 'staff',
        'stream_url': 'https://example.test/live',
      });
      expect(
        (await cameraUpdate).events.toString(),
        isNot(contains('example.test')),
      );
      expect((await service.cameras(estate)).single['audience'], 'staff');
      final scheduleUpdate = waitFor(first, 'bulletins');
      await web.post('$path/management/bulletins', {
        'kind': 'jadwal',
        'title': 'Blok A',
        'weekdays': '1,4',
        'pickup_time': '07:00',
      });
      expect((await scheduleUpdate).events.last['section'], 'jadwal');
      expect(
        (await service.bulletins(estate, 'jadwal')).single['next_pickup'],
        endsWith('07:00:00+07:00'),
      );
      await web.post('$path/management/bulletins', {
        'kind': 'kontak',
        'title': 'Pos',
        'phone': '021 555 0101',
      });
      expect(
        (await service.bulletins(estate, 'kontak')).single['phone'],
        '0215550101',
      );
      await web.post('$path/management/bulletins', {
        'kind': 'lingkungan',
        'title': 'Air',
        'condition': 'Perbaikan',
        'body': 'Pipa sedang diperbaiki',
      });
      expect(
        (await service.bulletins(estate, 'lingkungan')).single['condition'],
        'Perbaikan',
      );
      final latest = (await service.notifications(estate)).first;
      expect(latest['section'], 'lingkungan');
      await service.markRead(estate, latest['id']);
      final maintenance = MaintenanceService(service, estate);
      final assetUpdate = waitFor(first, 'maintenance');
      final asset = await web.post('$path/management/maintenance/assets', {
        'name': 'Pompa utama',
        'code': 'PM-03',
        'category': 'Air',
        'location': 'Tandon',
        'condition': 'Baik',
        'active': true,
        'value': 0,
      });
      expect(
        (await assetUpdate).events.toString(),
        isNot(contains('Pompa utama')),
      );
      final vendor = await web.post('$path/management/maintenance/providers', {
        'name': 'Servis pompa',
        'kind': 'vendor',
        'specialty': 'Mesin',
        'phone': '0215550123',
        'active': true,
      });
      await maintenance.saveTicket({
        'title': 'Cek air',
        'estimate': 150000,
        'priority': 'Normal',
        'asset_id': asset['id'],
        'vendor_id': vendor['id'],
        'due': date,
      });
      Future<RowData> currentTicket() async =>
          workRows(await maintenance.board(), 'tickets').single;
      final ticket = await currentTicket();
      expect(ticket['status'], 'open');
      expect((await service.priorities(estate)).first['kind'], 'today_work');
      await maintenance.act(ticket, 'start');
      await maintenance.act(
        await currentTicket(),
        'submit',
        note: 'Pipa diganti',
      );
      final review = await currentTicket();
      final cashSignal = waitFor(first, 'finance');
      await maintenance.act(
        review,
        'complete',
        amount: 90000,
        day: date,
        category: 'Infrastruktur',
      );
      await cashSignal;
      await expectLater(
        maintenance.act(
          review,
          'complete',
          amount: 90000,
          day: date,
          category: 'Infrastruktur',
        ),
        throwsA(isA<ApiError>()),
      );
      expect(
        workRows(await maintenance.board(), 'costs').single['amount'],
        90000,
      );
      expect(
        (await maintenance.history(ticket['id'])).first['action'],
        'complete',
      );
      final list = await service.notifications(estate);
      expect(list.first['topic'], 'maintenance');
      final itemSignal = waitFor(first, 'inbox');
      await service.readOne(estate, list.first['id']);
      await itemSignal;
      final updated = await service.notifications(estate);
      expect(updated[0]['unread'], false);
      expect(updated[1]['unread'], true);
      expect((await web.get('$path/notifications'))['items'][0]['read'], true);
      await service.markRead(estate, list.first['id']);
      final receiver = await app.post('/push/device', {'platform': 'android'});
      expect(receiver['secret'], startsWith('push_'));
      expect((await app.get('/push/device'))['platform'], 'android');
      await first.dispose();

      await offline.restore();
      const photo =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
      final payload = {
        'id': 'report-1',
        'photo': photo,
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
      final complaints = ComplaintService(
        ResidentService(restored, resumed),
        estate,
      );
      final target = (await complaints.quality())['targets'].firstWhere(
        (t) => t['category'] == 'Keamanan',
      );
      await complaints.saveTarget(target, 6);
      await complaints.advance('report-1', 1, 'Diproses', photo: photo);
      expect((await service.reports(estate)).single['status'], 'Diproses');
      await web.request('PUT', '$path/management/reports/report-1', {
        'cycle': 1,
        'status': 'Selesai',
        'result': 'Engsel diganti',
        'photo': photo,
      });
      final history = await complaints.history('report-1');
      expect(history['status'], 'Selesai');
      expect(history['cycles'].single['result'], 'Engsel diganti');
      expect(history['photos'].length, 3);
      final bytes = await complaints.photo(history['photos'].first['id']);
      expect(bytes.take(2), [255, 216]);
      await complaints.rate('report-1', 1, 4, 'Rapi');
      await expectLater(
        complaints.rate('report-1', 1, 5, ''),
        throwsA(isA<ApiError>()),
      );
      await complaints.reopen('report-1', 1, 'Masih tersendat', photo: photo);
      final cycles = (await complaints.history('report-1'))['cycles'];
      expect(cycles.last['stars'], 4);
      expect(cycles.first['cycle'], 2);
      expect(cycles.first['deadline'] - cycles.first['opened'], 6 * 3600);
      await expectLater(
        web.changePassword('wrong-password', 'pass-test-456'),
        throwsA(isA<ApiError>().having((e) => e.status, 'status', 400)),
      );
      expect(web.signedIn, isTrue);
      await web.changePassword(password, 'pass-test-456');
      expect(web.signedIn, isFalse);
      await expectLater(restored.get('/me/access'), throwsA(isA<ApiError>()));
      expect(restored.signedIn, isFalse);
      final revoked = await client.get(
        app.url('/push/events'),
        headers: {'Authorization': 'Bearer ${receiver['secret']}'},
      ).timeout(const Duration(seconds: 8));
      expect(revoked.statusCode, 401);
      await expectLater(
        web.login(email: email, password: password),
        throwsA(isA<ApiError>().having((e) => e.status, 'status', 401)),
      );
      await web.login(email: email, password: 'pass-test-456');
      expect(web.signedIn, isTrue);
      expect((await web.get('/me/access'))['user']['email'], email);
    },
    skip: exe == null
        ? 'Tetapkan GO_TEST_BINARY dengan path absolut binary Go.'
        : false,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
