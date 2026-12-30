import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/community_service.dart';
import 'package:perumahan/main.dart';
import 'package:perumahan/app/modules/home/controllers/home_controller.dart';
import 'package:perumahan/app/data/go_client.dart';
import 'memory_vault.dart';

class _SlowStorage extends MemoryVault {
  final initial = Completer<String?>();
  int reads = 0;
  @override
  Future<String?> read(String key) =>
      reads++ == 0 ? initial.future : super.read(key);
}

void main() {
  void usePhoneSize(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  const user = '00000000-0000-4000-8000-000000000001';
  const estate = '00000000-0000-4000-8000-000000000002';
  late GoClient client;
  late List<Map<String, dynamic>> reports;
  late List<http.Request> requests;
  var active = true;
  var role = 'resident', duty = '';
  var admin = false, multi = false;
  late StreamController<List<int>> events;

  setUp(() {
    active = true;
    role = 'resident';
    duty = '';
    admin = multi = false;
    events = StreamController<List<int>>();
    Get.testMode = true;
    reports = [];
    requests = [];
    var booked = false;
    var read = 0;
    final readItems = <int>{};
    String? reference;
    client = GoClient(Uri.parse('https://test.invalid/api/v1'), MemoryVault(),
        streamClient: () => MockClient.streaming(
            (request, body) async => http.StreamedResponse(events.stream, 200)),
        httpClient: MockClient((request) async {
          requests.add(request);
          final table = request.url.pathSegments.last;
          final body = request.body.isEmpty ? {} : jsonDecode(request.body);
          Object? response = [];
          var status = 200;
          switch (table) {
            case 'login':
              if (body['password'] == 'wrong') {
                status = 401;
                response = {'error': 'Email atau kata sandi salah.'};
              } else {
                response = {
                  'access_token': 'test.token.signature',
                  'expires_at': '2099-01-01T00:00:00Z',
                  'user': {'id': user}
                };
              }
            case 'emergencies':
              if (request.method=='POST') response={'id':'sos-1'};
            case 'priorities':
              response = [
                {'topic':'dues','kind':'late_dues','title':'Iuran tertunggak',
                 'level':'urgent','amount':50000,'count':1,'date':'2026-12-01'}
              ];
            case 'notifications':
              response = {
                'items': [
                  {
                    'id': 3,
                    'read': readItems.contains(3),
                    'topic': 'dues',
                    'message': 'Tagihan iuran baru',
                    'created_at': '2026-12-02T01:00:00Z'
                  }
                ],
                'read_through': read
              };
            case 'read':
              if (body['through'] != null) read = body['through'];
              if (body['id'] != null) readItems.add(body['id']);
              response = {};
            case 'change-password':
              if (body['current_password'] != 'test-password') {
                status = 400;
                response = {'error': 'Kata sandi saat ini salah.'};
              } else {
                response = {};
              }
            case 'forgot':
              response = {};
            case 'overview':
              response = {'estates': 18, 'sessions': 23};
            case 'access':
              response = {
                'user': {
                  'id': user,
                  'email': 'warga@example.test',
                  'full_name': 'Dina Uji',
                  'phone': '08000000'
                },
                'admin': admin,
                'memberships': active
                    ? [
                        {
                          'residential_id': estate,
                          'role': role,
                          'duty': duty,
                          'residentials': {
                            'name': 'Perumahan Uji',
                            'phone': '08000001'
                          }
                        },
                        if (multi)
                          {
                            'residential_id': '00000000-0000-4000-8000-000000000003',
                            'role': 'security',
                            'duty': 'coordinator',
                            'residentials': {'name': 'Puri Baru'}
                          }
                      ]
                    : [],
                'occupants': [
                  {
                    'residential_id': estate,
                    'houses': {
                      'block': 'A',
                      'house_number': '17',
                      'is_payer': true
                    }
                  }
                ]
              };
            case 'reports':
              if (request.method == 'POST') {
                reports.add({
                  ...body,
                  'status': 'Menunggu',
                  'created_at': '2026-12-02T01:00:00Z'
                });
                response = {'id': body['id']};
              } else {
                response = reports;
              }
            case 'cameras':
              response = [
                {
                  'id': 'one',
                  'name': 'Kamera taman',
                  'location': 'Barat',
                  'is_online': true,
                  'stream_url': 'https://example.test/live'
                },
                {
                  'id': 'two',
                  'name': 'Kamera gerbang',
                  'location': 'Timur',
                  'is_online': false
                },
              ];
            case 'logout':
              response = {};
            case 'reservations':
              response = [
                {
                  'slot_id': 'slot-test',
                  'facility': 'Aula uji',
                  'starts_at': '2099-01-01T01:00:00Z',
                  'ends_at': '2099-01-01T02:00:00Z',
                  'status': booked ? 'pending' : 'cancelled',
                  'mine': true
                }
              ];
            case 'slots':
              response = [
                {
                  'slot_id': 'slot-test',
                  'facility': 'Aula uji',
                  'starts_at': '2099-01-01T01:00:00Z',
                  'ends_at': '2099-01-01T02:00:00Z',
                  'approval': true,
                  'capacity': 20,
                  'status': booked ? 'pending' : '',
                  'booked': booked,
                  'mine': booked
                }
              ];
            case 'booking':
              booked = request.method == 'POST';
              response = {'slot_id': 'slot-test'};
            case 'finance':
              response = {
                'balance': 80000,
                'income': 90000,
                'expense': 10000,
                'opening': 0,
                'closing': 80000,
                'months': [
                  {'month': '2026-12', 'income': 90000, 'expense': 10000}
                ],
                'budgets': [
                  {'category': 'Kebersihan', 'spent': 10000, 'amount': 20000}
                ]
              };
            case 'dues':
              response = [
                {
                  'id': 'due-test',
                  'title': 'Iuran taman',
                  'amount': 5000,
                  'due_date': '2026-12-01',
                  'paid_at': null,
                  'due_confirmations':
                      reference == null ? null : {'reference': reference}
                }
              ];
            case 'confirmation':
              expect(body['expected'], 5000);
              expect(body['amount'], 3500);
              reference = body['reference'];
              response = {'id': body['id']};
          }
          return http.Response(
              status == 204 ? '' : jsonEncode(response), status,
              request: request, headers: {'content-type': 'application/json'});
        }));
  });
  tearDown(() async {
    await client.dispose();
    Get.reset();
  });

  testWidgets(
      'Penyimpanan lambat dapat dicoba lagi tanpa mengaktifkan sesi usang',
      (tester) async {
    usePhoneSize(tester);
    final vault = _SlowStorage();
    final fresh = GoClient(Uri.parse('https://example.test/api/v1'), vault);
    addTearDown(fresh.dispose);
    await tester.pumpWidget(SessionLoader(client: fresh));
    expect(find.text('Memeriksa sesi…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    vault.initial.complete(jsonEncode({
      'uid': 'other',
      'token': 'old',
      'expires_at': '2099-01-01T00:00:00Z'
    }));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ElevatedButton, 'Login'), findsOneWidget);
    expect(fresh.signedIn, isFalse);
  });

  Future<void> dashboard(WidgetTester tester, {double width = 390}) async {
    usePhoneSize(tester);
    tester.view.physicalSize = Size(width, 844);
    await client.login(email: 'warga@example.test', password: 'test-password');
    await tester.pumpWidget(MyApp(client: client, realtime: false));
    await tester.pumpAndSettle();
  }

  testWidgets('Menu dari tab lain, pencarian, penghapusan dan pintasan penghuni', (tester) async {
    await dashboard(tester, width: 320);
    expect(find.text('Iuran').hitTestable(), findsOneWidget);
    expect(find.text('Laporan Keamanan').hitTestable(), findsOneWidget);
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    final search = find.descendant(of: find.byType(SearchBar), matching: find.byType(EditableText));
    for (final denied in ['patroli', 'verifikasi iuran', 'persediaan', 'rekaman', 'jadwal iuran']) {
      await tester.enterText(search, denied);
      await tester.pumpAndSettle();
      expect(find.textContaining('Menu tidak ditemukan'), findsOneWidget);
    }
    await tester.tap(find.byTooltip('Hapus pencarian'));
    await tester.pumpAndSettle();
    expect(find.text('Iuran'), findsOneWidget);
    await tester.enterText(search, 'qr tamu');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pos keamanan'));
    await tester.pumpAndSettle();
    expect(find.text('Kendaraan'), findsOneWidget);
    expect(find.text('Piket'), findsNothing);
  });

  testWidgets('Perubahan akses saat menu terbuka membatalkan tujuan yang lama', (tester) async {
    role = 'owner';
    await dashboard(tester);
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    expect(find.text('Jadwal iuran bulanan'), findsOneWidget);
    role = 'resident';
    Get.find<HomeController>().refreshAccount();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jadwal iuran bulanan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Akses berubah'), findsOneWidget);
    expect(find.text('Iuran'), findsOneWidget);
    expect(requests.any((r) => r.url.path.contains('/management/')), isFalse);
  });

  testWidgets('Berganti lokasi memperbarui pintasan dan hak akses menu', (tester) async {
    multi = true;
    duty = 'treasurer';
    await dashboard(tester);
    expect(find.text('Verifikasi iuran warga'), findsOneWidget);
    expect(find.text('Persediaan dan pengadaan'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Puri Baru').last);
    await tester.pumpAndSettle();
    expect(find.text('Rekaman & arsip'), findsOneWidget);
    expect(find.text('Patroli'), findsOneWidget);
    expect(find.text('Verifikasi iuran warga'), findsNothing);
    await tester.tap(find.text('Semua menu'));
    await tester.pumpAndSettle();
    expect(find.text('Tamu & QR'), findsOneWidget);
    expect(find.text('Keuangan'), findsNothing);
    await tester.tap(find.text('Tamu & QR'));
    await tester.pumpAndSettle();
    expect(requests.any((r) => r.url.path.endsWith('000000000003/visits')), isTrue);
  });

  for (final (access, task, shortcut) in [
    ('owner', '', 'Jadwal iuran bulanan'),
    ('security', '', 'Jadwal piket'),
    ('resident', 'secretary', 'Surat warga'),
    ('resident', 'auditor', 'Periksa iuran warga'),
  ]) {
    testWidgets('Pintasan $access $task pada layar kecil', (tester) async {
      role = access;
      duty = task;
      await dashboard(tester, width: 320);
      expect(find.text(shortcut).hitTestable(), findsOneWidget);
      expect(find.byTooltip('Notifikasi').hitTestable(), findsOneWidget);
      expect(find.text('Minta bantuan darurat').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('Admin dapat membaca ringkasan tanpa keanggotaan', (tester) async {
    active = false;
    admin = true;
    await dashboard(tester);
    expect(find.text('Dasbor admin platform'), findsOneWidget);
    expect(find.text('18'), findsOneWidget);
    expect(find.text('23'), findsOneWidget);
    expect(find.text('Keamanan akun'), findsOneWidget);
    expect(requests.any((r) => r.url.path.contains('/residentials/')), isFalse);
  });

  testWidgets('Pos keamanan membatasi menu penghuni dan meminta konfirmasi SOS', (tester) async {
    usePhoneSize(tester);
    await client.login(email: 'warga@example.test', password: 'test-password');
    await tester.pumpWidget(MyApp(client: client, realtime: false));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pos keamanan'));
    await tester.pumpAndSettle();
    expect(find.text('Piket'), findsNothing);
    expect(find.text('Pindai QR'), findsNothing);
    await tester.tap(find.text('Kendaraan'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah kendaraan'), findsOneWidget);
    await tester.tap(find.text('Darurat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Minta bantuan darurat'));
    await tester.pumpAndSettle();
    final alarms=requests.where((r)=>r.method=='POST' && r.url.path.endsWith('/emergencies'));
    expect(alarms,isEmpty);
    expect(find.text('Blok A No. 17'),findsOneWidget);
    await tester.tap(find.text('Kirim permintaan darurat'));
    await tester.pumpAndSettle();
    expect(jsonDecode(alarms.single.body),{'location':'Blok A No. 17','category':'Keamanan'});
  });

  testWidgets('Dasbor memuat ulang notifikasi saat SSE masuk', (tester) async {
    usePhoneSize(tester);
    await client.login(email: 'warga@example.test', password: 'test-password');
    await tester.pumpWidget(MyApp(client: client));
    await tester.pumpAndSettle();
    int inboxReads() =>
        requests.where((r) => r.url.path.endsWith('/notifications')).length;
    final before = inboxReads();
    events.add(utf8.encode('data: {"cursor":2,"reset":true,"events":[]}\n\n'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Terhubung'), findsOneWidget);
    int priorityReads() =>
        requests.where((r) => r.url.path.endsWith('/priorities')).length;
    final previous = priorityReads();
    final ready = inboxReads();
    expect(ready, greaterThan(before));
    events.add(utf8.encode(
        'data: {"cursor":3,"reset":false,"events":[{"id":3,"estate_id":"$estate","topic":"dues","message":"Tagihan iuran baru"}]}\n\n'));
    await tester.pumpAndSettle();
    expect(inboxReads(), greaterThan(ready));
    expect(priorityReads(), greaterThan(previous));
    await tester.pumpWidget(const SizedBox.shrink());
    await events.close();
  });

  testWidgets('Login, laporan baru, filter CCTV, profil dan keluar',
      (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(MyApp(client: client, realtime: false));
    await tester.pumpAndSettle();
    expect(find.text('Register'), findsNothing);
    final enter = find.widgetWithText(ElevatedButton, 'Login');
    expect(Theme.of(tester.element(enter)).colorScheme.primary,
        const Color(0xFF176B55));
    await tester.tap(enter);
    await tester.pump();
    expect(find.text('Masukkan email yang valid.'), findsOneWidget);
    await tester.enterText(
        find.byType(TextFormField).first, 'warga@example.test');
    await tester.enterText(find.byType(TextFormField).last, 'wrong');
    await tester.tap(enter);
    await tester.pumpAndSettle();
    expect(find.text('Email atau kata sandi salah.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, 'test-password');
    await tester.tap(enter);
    await tester.pumpAndSettle();
    expect(find.text('Dina Uji'), findsOneWidget);
    final access =
        requests.firstWhere((r) => r.url.path.endsWith('/me/access'));
    expect(access.headers['Authorization'], 'Bearer test.token.signature');
    expect(access.headers.containsKey('X-Client'), isFalse);
    await tester.tap(find.text('Laporan Keamanan'));
    await tester.pumpAndSettle();
    for (final (i, value)
        in ['Pintu rusak', 'Gerbang barat', 'Engsel rusak'].indexed) {
      await tester.enterText(find.byType(TextFormField).at(i), value);
    }
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(
        requests.any((r) =>
            r.method == 'POST' &&
            r.url.path == '/api/v1/residentials/$estate/reports'),
        isTrue);
    expect(reports.single['category'], 'Keamanan');
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    expect(find.text('Pintu rusak'), findsOneWidget);
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Selesai'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Selesai'));
    await tester.pumpAndSettle();
    expect(find.text('Pintu rusak'), findsNothing);

    await tester.tap(find.byType(NavigationDestination).at(2));
    await tester.pumpAndSettle();
    expect(find.text('Kamera taman'), findsOneWidget);
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Offline'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Offline'));
    await tester.pumpAndSettle();
    expect(find.text('Kamera gerbang'), findsOneWidget);
    expect(find.text('Kamera taman'), findsNothing);
    await tester.enterText(find.byType(TextField), 'barat');
    await tester.pumpAndSettle();
    expect(find.text('Kamera tidak ditemukan.'), findsOneWidget);

    await tester.tap(find.byType(NavigationDestination).at(3));
    await tester.pumpAndSettle();
    expect(find.text('Blok A · No. 17 · Penanggung jawab iuran rumah'),
        findsOneWidget);
    await tester.ensureVisible(find.text('Keluar dari Akun'));
    await tester.tap(find.text('Keluar dari Akun'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Keluar'));
    await tester.pumpAndSettle();
    expect(enter, findsOneWidget);
    expect(find.text('Dina Uji'), findsNothing);
    expect(client.signedIn, isFalse);
  });

  Future<void> openPasswordForm(WidgetTester tester) async {
    usePhoneSize(tester);
    await client.login(email: 'warga@example.test', password: 'test-password');
    await tester.pumpWidget(MyApp(client: client, realtime: false));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NavigationDestination).at(3));
    await tester.pumpAndSettle();
    final menu = find.text('Ubah kata sandi');
    await tester.ensureVisible(menu);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    final inputs = find.byType(TextFormField);
    expect(inputs, findsNWidgets(3));
  }

  testWidgets('Ganti kata sandi di Profil mengakhiri sesi dan kembali ke Login',
      (tester) async {
    await openPasswordForm(tester);
    final inputs = find.byType(TextFormField);
    await tester.enterText(inputs.at(0), 'test-password');
    await tester.enterText(inputs.at(1), 'pass-baru-2026');
    await tester.enterText(inputs.at(2), 'pass-baru-2026');
    await tester.tap(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final sent = requests.where((r) => r.url.path.endsWith('/change-password'));
    expect(jsonDecode(sent.single.body), {
      'current_password': 'test-password',
      'password': 'pass-baru-2026',
    });
    expect(client.signedIn, isFalse);
    final enter = find.widgetWithText(ElevatedButton, 'Login');
    expect(enter, findsOneWidget);
    expect(Navigator.canPop(tester.element(enter)), isFalse);
    expect(find.text('Ubah kata sandi'), findsNothing);
    expect(find.textContaining('Kata sandi diperbarui'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.enterText(inputs.first, 'warga@example.test');
    await tester.enterText(inputs.last, 'pass-baru-2026');
    await tester.tap(enter);
    await tester.pumpAndSettle();
    expect(client.signedIn, isTrue);
    expect(find.byType(NavigationDestination), findsNWidgets(4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ganti kata sandi yang ditolak tetap di formulir dengan sesi aktif',
      (tester) async {
    await openPasswordForm(tester);
    final inputs = find.byType(TextFormField);
    Future<void> submit(String next, String repeat) async {
      await tester.enterText(inputs.at(1), next);
      await tester.enterText(inputs.at(2), repeat);
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(client.signedIn, isTrue);
      expect(find.text('Ubah kata sandi'), findsOneWidget);
      expect(find.textContaining('Kata sandi diperbarui'), findsNothing);
    }

    await tester.enterText(inputs.first, 'wrong');
    await submit('123456😀', '123456😀');
    expect(find.text('Gunakan minimal 8 karakter.'), findsOneWidget);
    await submit('é' * 37, 'é' * 37);
    expect(find.textContaining('72 byte'), findsOneWidget);
    await submit('pass-baru-2026', 'berbeda');
    expect(find.text('Kedua kata sandi harus sama.'), findsOneWidget);
    final sent = requests.where((r) => r.url.path.endsWith('/change-password'));
    expect(sent, isEmpty);
    await submit('pass-baru-2026', 'pass-baru-2026');
    expect(sent, hasLength(1));
    expect(find.text('Kata sandi saat ini salah.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Prioritas, pencarian dan status baca satu pesan', (tester) async {
    usePhoneSize(tester);
    await client.login(email:'warga@example.test',password:'test-password');
    await tester.pumpWidget(MyApp(client:client,realtime:false));
    await tester.pumpAndSettle();
    int priorityReads() =>
        requests.where((r) => r.url.path.endsWith('/priorities')).length;
    final refreshed = priorityReads();
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(priorityReads(), greaterThan(refreshed));
    await tester.tap(find.text('Iuran tertunggak'));
    await tester.pumpAndSettle();
    expect(requests.any((r)=>r.url.path.endsWith('/dues')),isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField),'asing');
    await tester.pumpAndSettle();
    expect(find.text('Tagihan iuran baru'),findsNothing);
    await tester.enterText(find.byType(TextField),'iuran');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Belum dibaca'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tandai dibaca'));
    await tester.pumpAndSettle();
    expect(find.text('Tagihan iuran baru'),findsNothing);
    expect(jsonDecode(requests.singleWhere((r)=>r.method=='PUT').body),{'id':3});
  });

  testWidgets('Notifikasi, status baca dan pengaturan ulang akun',
      (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(MyApp(client: client, realtime: false));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Lupa kata sandi?'));
    await tester.tap(find.text('Lupa kata sandi?'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byType(TextFormField).last, 'warga@example.test');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(requests.last.url.path, '/api/v1/auth/forgot');
    await client.login(email: 'warga@example.test', password: 'test-password');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Tagihan iuran baru'), findsOneWidget);
    expect(find.text('Baru'), findsOneWidget);
    await tester.tap(find.text('Tandai semua dibaca'));
    await tester.pumpAndSettle();
    expect(find.text('Baru'), findsNothing);
    final read = requests.singleWhere((r) => r.method == 'PUT');
    expect(read.url.path, '/api/v1/residentials/$estate/notifications/read');
    expect(jsonDecode(read.body)['through'], 3);
  });

  testWidgets('Sesi aktif tanpa keanggotaan tidak memuat layanan perumahan',
      (tester) async {
    active = false;
    await client.login(email: 'warga@example.test', password: 'test-password');
    await tester.pumpWidget(MyApp(client: client, realtime: false));
    await tester.pumpAndSettle();
    expect(find.textContaining('belum memiliki keanggotaan aktif'),
        findsOneWidget);
    expect(requests.where((r) => r.url.path.endsWith('/cameras')), isEmpty);
    expect(find.byType(NavigationDestination), findsNothing);
  });

  testWidgets(
      'Akun aktif dapat pesan, batalkan slot, dan konfirmasi iuran sendiri',
      (tester) async {
    usePhoneSize(tester);
    await client.login(email: 'warga@example.test', password: 'test-password');
    await tester.pumpWidget(MyApp(client: client, realtime: false));
    await tester.pumpAndSettle();
    Future<void> tapText(String label) async {
      final target = find.text(label);
      if (target.evaluate().isEmpty) {
        await tester.dragUntilVisible(
            target, find.byType(CustomScrollView), const Offset(0, -260));
      }
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      if ((label == 'Booking' || label == 'Iuran') &&
          target.hitTestable().evaluate().isEmpty) {
        // The dashboard grid scrolls with its parent, behind the bottom bar.
        await tester.drag(find.byType(CustomScrollView).first,
            const Offset(0, -250));
        await tester.pumpAndSettle();
      }
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tester.drag(find.text('Selamat Datang,'), const Offset(0, 380));
    await tester.pumpAndSettle();
    await tapText('Booking');
    expect(find.textContaining('Kapasitas 20 orang'), findsOneWidget);
    await tapText('Pesan');
    await tapText('Ya');
    expect(find.textContaining('Pesanan saya'), findsOneWidget);
    await tapText('Riwayat reservasi');
    expect(find.text('Menunggu persetujuan'), findsOneWidget);
    expect(find.text('Setujui'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapText('Batalkan');
    await tapText('Ya');
    expect(find.text('Pesan'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapText('Iuran');
    await tapText('Keuangan perumahan');
    expect(find.text('Saldo kas saat ini'), findsOneWidget);
    await tapText('Tahunan');
    expect(find.text('Arus kas bulanan'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapText('Konfirmasi');
    expect(find.text('Lampirkan bukti transfer'), findsOneWidget);
    expect(find.text('5000'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'TRF-UJI');
    await tester.enterText(find.byType(TextFormField).last, '3500');
    await tapText('Simpan');
    expect(find.textContaining('Menunggu verifikasi'), findsOneWidget);
    expect(find.textContaining('TRF-UJI'), findsOneWidget);
    expect(
        requests.any((r) =>
            r.url.path ==
            '/api/v1/residentials/$estate/dues/due-test/confirmation'),
        isTrue);
  });

  test(
      'Prakiraan memakai kode wilayah perumahan dan menyaring data kedaluwarsa',
      () async {
    final rows =
        await weatherForecast('31.71.03.1001', client: MockClient((r) async {
      expect(r.url.queryParameters['adm4'], '31.71.03.1001');
      return http.Response(
          jsonEncode({
            'lokasi': {'desa': 'Desa Uji'},
            'data': [
              {
                'cuaca': [
                  [
                    {
                      'utc_datetime': '2020-01-01 01:00:00',
                      'weather_desc': 'Lama'
                    },
                    {
                      'utc_datetime': '2099-01-01 01:00:00',
                      'weather_desc': 'Cerah',
                      't': 28
                    },
                  ]
                ]
              }
            ]
          }),
          200);
    }));
    expect(rows.single['weather_desc'], 'Cerah');
    expect(rows.single['village'], 'Desa Uji');
  });
}
