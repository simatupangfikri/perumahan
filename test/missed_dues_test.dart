import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/resident_service.dart';
import 'package:perumahan/app/modules/services/community_view.dart';
import 'memory_vault.dart';

const plan = {
  'id': 'a',
  'title': 'Kebersihan',
  'per_house': true,
  'active': false,
  'amount': 24000,
  'missed': [
    {'month': '2026-02', 'due_date': '2026-02-28', 'amount': 15000}
  ]
};
RowData preview({bool perHouse = true, bool empty = false}) => {
      'month': '2026-02',
      'title': 'Kebersihan',
      'per_house': perHouse,
      'amount': 15000,
      'due_date': '2026-02-28',
      'targets': [
        if (!empty)
          {
            'user_id': 'u',
            'house_id': 'h',
            'name': 'Ayu',
            'houses': 'A / 1',
            'state': 'ready'
          },
        if (!empty && perHouse)
          {
            'user_id': 'u',
            'house_id': 'h2',
            'name': 'Ayu',
            'houses': 'A / 2',
            'state': 'ready'
          },
        {
          'user_id': 'p',
          'house_id': 'dup',
          'name': 'Doni',
          'houses': 'B / 3',
          'state': 'duplicate'
        },
        if (perHouse)
          {'house_id': 'none', 'houses': 'B / 4', 'state': 'missing_payer'}
      ],
      'version': 'v1',
      'total': empty
          ? 0
          : perHouse
              ? 30000
              : 15000,
      'ready': empty
          ? 0
          : perHouse
              ? 2
              : 1,
      'missing': perHouse ? 1 : 0,
      'duplicates': 1
    };
http.Response ok(Object data) => http.Response(jsonEncode(data), 200);
Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> open(
    WidgetTester tester, http.Response Function(http.Request) handler,
    {String role = 'owner', String? section}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final api = GoClient(Uri.parse('http://localhost:8080/api/v1'), MemoryVault(),
      httpClient: MockClient((r) async => handler(r)));
  final sync = LiveSync(api);
  Get.put(ResidentService(api, sync));
  addTearDown(api.dispose);
  addTearDown(sync.dispose);
  addTearDown(() => Get.reset());
  final estate = Estate({'role': role, 'residential_id': 'e'}, []);
  await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: Builder(
              builder: (context) => TextButton(
                  onPressed: () => section == null
                      ? openTariffSchedules(context, estate)
                      : openAttention(context, estate,
                          {'topic': 'dues', 'section': section}),
                  child: const Text('Buka'))))));
  await tap(tester, find.text('Buka'));
}

Future<void> reason(WidgetTester tester, String action) async {
  final button = find.text(action);
  expect(
      tester
          .widget<FilledButton>(
              find.ancestor(of: button, matching: find.byType(FilledButton)))
          .onPressed,
      isNull);
  await tester.enterText(
      find.descendant(
          of: find.byType(AlertDialog), matching: find.byType(TextField)),
      '  Disetujui  ');
  await tester.pumpAndSettle();
  await tap(tester, button);
}

void main() {
  testWidgets(
      'Notifikasi membuka periode terlewat. Rumah dipilih dengan ID walau pembayarnya sama',
      (tester) async {
    int writes = 0;
    await open(tester, (r) {
      if (r.method == 'POST') {
        writes++;
        expect(jsonDecode(r.body), {
          'month': '2026-02',
          'decision': 'issued',
          'reason': 'Disetujui',
          'selected': ['h2'],
          'version': 'v1'
        });
        return ok({'created': 1, 'skipped': 0});
      }
      if (r.url.path.endsWith('/missed')) {
        expect(r.url.queryParameters, {'month': '2026-02'});
        return ok(preview());
      }
      return ok([
        plan,
        {...plan, 'title': 'Lain', 'missed': []}
      ]);
    }, section: 'missed_dues');
    expect(find.textContaining('Lain'), findsNothing);
    await tap(tester, find.text('Tinjau 2026-02'));
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('Sudah ditagih'), findsOneWidget);
    expect(find.text('Belum ada pembayar'), findsOneWidget);
    await tap(tester, find.text('B / 3 · Doni'));
    expect(find.textContaining('0 dipilih'), findsOneWidget);
    await tap(tester, find.text('A / 2 · Ayu'));
    expect(find.textContaining('1 dipilih · Rp 15.000'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'B / 3');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Tinjau pilihan'));
    expect(find.text('A / 2 · Ayu'), findsOneWidget);
    expect(find.text('A / 1 · Ayu'), findsNothing);
    expect(writes, 0);
    await reason(tester, 'Terbitkan sekarang');
    expect(writes, 1);
    expect(find.textContaining('1 terbit · Rp 15.000'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'Konflik versi mengosongkan pilihan akun. Semua duplikat bisa ditutup dan dilihat di riwayat',
      (tester) async {
    int writes = 0;
    await open(tester, (r) {
      if (r.url.path.endsWith('/history')) {
        expect(r.url.queryParameters['page'], '1');
        return ok({
          'items': [
            {
              'decision': 'dismissed',
              'name': 'Pemilik',
              'month': '2026-02',
              'amount': 15000,
              'due_date': '2026-02-28',
              'created': 0,
              'reason': 'Disetujui',
              'decided': 1700000000
            }
          ],
          'more': false
        });
      }
      if (r.method == 'POST') {
        writes++;
        final body = jsonDecode(r.body);
        if (writes == 1) {
          expect(body['selected'], ['u']);
          return http.Response('{"error":"Berubah"}', 409);
        }
        expect(body['selected'], isEmpty);
        expect(body['decision'], 'dismissed');
        expect(body['version'], 'v2');
        return ok({'created': 0});
      }
      if (r.url.path.endsWith('/missed')) {
        return ok({
          ...preview(perHouse: false, empty: writes > 0),
          'version': writes > 0 ? 'v2' : 'v1'
        });
      }
      return ok([
        {...plan, 'per_house': false}
      ]);
    });
    await tap(tester, find.text('Tinjau 2026-02'));
    await tap(tester, find.text('Pilih semua yang siap'));
    await tap(tester, find.text('Tinjau pilihan'));
    await reason(tester, 'Terbitkan sekarang');
    expect(find.textContaining('Data berubah'), findsOneWidget);
    expect(find.textContaining('0 dipilih'), findsOneWidget);
    await tap(tester, find.text('Tutup tanpa menerbitkan'));
    await reason(tester, 'Konfirmasi penutupan');
    expect(writes, 2);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -350));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Riwayat keputusan'));
    expect(find.textContaining('Ditutup tanpa tagihan baru'), findsOneWidget);
    expect(find.textContaining('Disetujui'), findsOneWidget);
  });
  testWidgets(
      'Jadwal umum akun meninjau nominal dan menyimpan versi yang benar',
      (tester) async {
    int commits = 0;
    await open(tester, (r) {
      if (r.method == 'GET') {
        expect(r.url.path.endsWith('/schedules'), isTrue);
        return ok([]);
      }
      final body = jsonDecode(r.body);
      expect(body['per_house'], isFalse);
      expect(body['amount'], 15000);
      expect(body.containsKey('tariff_id'), isFalse);
      if (r.url.path.endsWith('/preview')) {
        return ok({
          ...preview(perHouse: false),
          'schedule': {
            ...body,
            'next_issue': '2026-02-02',
            'next_due': '2026-02-28'
          },
          'immediate': true
        });
      }
      commits++;
      expect(body['version'], 'v1');
      return ok({'issued': 1, 'skipped': 1});
    });
    await tap(tester, find.text('Jadwal umum baru'));
    await tap(tester, find.byType(DropdownButtonFormField<bool>));
    await tap(tester, find.text('Per akun warga').last);
    await tester.enterText(find.byType(TextFormField).at(0), '15000');
    await tester.enterText(find.byType(TextFormField).at(1), 'Kebersihan');
    await tap(tester, find.text('Lihat pratinjau'));
    expect(commits, 0);
    expect(find.textContaining('langsung diterbitkan'), findsOneWidget);
    await tap(tester, find.text('Simpan jadwal umum'));
    expect(commits, 1);
  });
  testWidgets(
      'Jadwal umum bisa dilanjutkan setelah meninjau revisi dan tanggal',
      (tester) async {
    int saves = 0;
    final schedule = {
      ...plan,
      'revision': 7,
      'remind': true,
      'issue_day': 5,
      'due_day': 21,
      'start_month': '2026-01'
    };
    await open(tester, (r) {
      if (r.method == 'GET') return ok([schedule]);
      final body = jsonDecode(r.body);
      expect(body['revision'], 7);
      expect(body['active'], isTrue);
      expect(body['amount'], 24000);
      expect(body['per_house'], isTrue);
      if (r.url.path.endsWith('/preview')) {
        expect(body['schedule_id'], 'a');
        return ok({
          ...preview(),
          'schedule': {
            ...schedule,
            'active': true,
            'next_issue': '2027-01-05',
            'next_due': '2027-01-21'
          },
          'immediate': false
        });
      }
      expect(r.method, 'PUT');
      expect(r.url.path.endsWith('/schedules/a'), isTrue);
      expect(body['version'], 'v1');
      saves++;
      return ok({});
    });
    await tester.drag(find.byType(ListView), const Offset(0, -350));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Lanjutkan'));
    await tap(tester, find.text('Lihat pratinjau'));
    expect(saves, 0);
    expect(find.textContaining('2027-01-05'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -350));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Lanjutkan jadwal'));
    expect(saves, 1);
  });
  testWidgets('Warga tidak dapat membuka jadwal pengelola', (tester) async {
    await open(
        tester, (r) => throw StateError('Tidak boleh mengakses API pengelola'),
        role: 'resident');
    expect(find.text('Jadwal umum baru'), findsNothing);
  });
}
