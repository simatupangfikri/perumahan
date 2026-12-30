import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/app/data/gate_service.dart';
import 'package:perumahan/app/data/resident_service.dart';
import 'package:perumahan/app/modules/gate/pass.dart';
import 'package:perumahan/app/modules/services/community_view.dart';
import 'package:perumahan/widgets/route_guard.dart';

import 'memory_vault.dart';

void main() {
  late GoClient api;
  late ResidentService service;
  late Completer<http.Response> response;
  late List<http.Request> sent;
  const login =
      '{"access_token":"local","user":{"id":"owner"},"expires_at":"2099-01-01T00:00:00Z"}';
  setUp(() async {
    sent = [];
    api = GoClient(
      Uri.parse('https://example.test/api/v1'),
      MemoryVault(),
      httpClient: MockClient((req) async {
        if (req.url.path.endsWith('/login')) return http.Response(login, 200);
        if (req.url.path.endsWith('/check')) {
          return http.Response(
            jsonEncode({
              'id': 'v',
              'guest_name': 'Dina',
              'host': 'Warga',
              'plate': '',
              'visit_date': '2026-12-12',
              'purpose': 'Keluarga',
            }),
            200,
          );
        }
        response = Completer<http.Response>();
        sent.add(req);
        return response.future;
      }),
    );
    await api.login(email: 'owner@example.test', password: 'local-test');
    service = ResidentService(api, LiveSync(api));
  });
  tearDown(() async {
    await service.sync.dispose();
    await api.dispose();
  });
  Future<NavigatorState> present(WidgetTester tester, Widget screen) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        home: const Scaffold(body: Text('Beranda')),
      ),
    );
    final nav = key.currentState!;
    nav.push(MaterialPageRoute<bool>(builder: (_) => screen));
    await tester.pumpAndSettle();
    return nav;
  }

  Future<void> press(WidgetTester tester, String label) async {
    final target = find.text(label);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  PaymentReview payment() => PaymentReview(
        estate: Estate({'role': 'owner', 'residential_id': 'e'}, []),
        service: service,
        row: const {
          'id': 'd',
          'title': 'Iuran',
          'name': 'Rini',
          'amount': 50000,
          'user_id': 'other',
          'due_date': '2026-12-15',
          'due_confirmations': {'created_at': 'today', 'reference': 'uji'},
        },
      );

  testWidgets('Tombol lama tidak menutup layar lain atau beranda', (
    tester,
  ) async {
    final nav = await present(tester, const Scaffold(body: Text('Formulir')));
    final form = tester.element(find.text('Formulir'));
    bool closeForm() => form.popIfCurrent(true);
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Layar lain')),
      ),
    );
    await tester.pumpAndSettle();
    expect(form.mounted, isTrue);
    expect(closeForm(), isFalse);
    expect(find.text('Layar lain'), findsOneWidget);
    nav.pop();
    await tester.pumpAndSettle();
    expect(closeForm(), isTrue);
    await tester.pumpAndSettle();
    expect(closeForm(), isFalse);
    final home = tester.element(find.text('Beranda'));
    expect(home.popIfCurrent(), isFalse);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Beranda'), findsOneWidget);
  });
  testWidgets(
    'QR tamu tidak menutup halaman pengganti saat server menjawab terlambat',
    (tester) async {
      final nav = await present(tester, CheckPass(GateService(service, 'e')));
      await tester.enterText(find.byType(TextField), 'a' * 32);
      await press(tester, 'Periksa kode');
      await tester.tap(find.text('Catat masuk'));
      await tester.pump();
      expect(sent.single.url.path, endsWith('/visits/v/arrival'));
      nav.pushAndRemoveUntil(
        MaterialPageRoute<bool>(
          builder: (_) => const Scaffold(body: Text('Masuk kembali')),
        ),
        (_) => false,
      );
      await tester.pump();
      response.complete(http.Response('{}', 200));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Masuk kembali'), findsOneWidget);
    },
  );
  testWidgets(
    'Kedaluwarsa sesi saat meninjau transfer tidak memicu error pada transisi login',
    (tester) async {
      final nav = await present(tester, payment());
      final sub = api.session.listen((signedIn) {
        if (!signedIn) {
          nav.pushAndRemoveUntil(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('Masuk kembali')),
            ),
            (_) => false,
          );
        }
      });
      addTearDown(sub.cancel);
      await press(tester, 'Setujui');
      await tester.tap(find.text('Tandai lunas'));
      await tester.pump();
      expect(sent.single.url.path, endsWith('/dues/d/review'));
      response.complete(http.Response('{"error":"Masuk kembali."}', 401));
      await tester.pumpAndSettle();
      expect(api.signedIn, isFalse);
      expect(tester.takeException(), isNull);
      expect(find.text('Masuk kembali'), findsOneWidget);
      expect(find.text('Pembayaran disetujui.'), findsNothing);
    },
  );
  testWidgets('Ketuk batal dua kali hanya menutup dialog pembayaran', (
    tester,
  ) async {
    await present(tester, payment());
    await press(tester, 'Setujui');
    final dismiss = tester
        .widget<TextButton>(find.widgetWithText(TextButton, 'Batal'))
        .onPressed!;
    dismiss();
    dismiss();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Rincian iuran'), findsOneWidget);
    expect(sent, isEmpty);
  });
  test(
    'Validasi sesi lama tidak dapat mengeluarkan akun yang baru masuk',
    () async {
      final restoring = api.restore();
      await Future<void>.delayed(Duration.zero);
      expect(sent.single.url.path, endsWith('/auth/session'));
      await api.clear();
      await api.login(email: 'owner@example.test', password: 'local-test');
      final generation = api.generation;
      response.complete(http.Response('{"error":"Sesi berakhir"}', 401));
      await restoring;
      expect(api.signedIn, isTrue);
      expect(api.generation, generation);
    },
  );
  test('Pembacaan antrean yang tertunda dibatalkan saat keluar', () async {
    await api.vault.write('outbox_${api.scope}', '[{"body":{"id":"draft"}}]');
    expect(await service.sync.outbox.list(), hasLength(1));
    final reading = service.sync.outbox.list();
    await api.clear();
    expect(await reading, isEmpty);
    expect(await service.sync.outbox.list(), isEmpty);
    await api.login(email: 'owner@example.test', password: 'local-test');
    expect((await service.sync.outbox.list()).single['body']['id'], 'draft');
  });
  test(
    'Balasan logout lama tidak boleh menghapus sesi yang lebih baru',
    () async {
      final old = api.logout();
      final stale = expectLater(old, throwsA(isA<ApiError>()));
      await Future<void>.delayed(Duration.zero);
      await api.clear();
      await api.login(email: 'owner@example.test', password: 'local-test');
      final generation = api.generation;
      response.complete(http.Response('{}', 200));
      await stale;
      expect(api.generation, generation);
      expect(api.signedIn, isTrue);
    },
  );
}
