import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perumahan/widgets/finance_view.dart';
import 'package:perumahan/app/data/go_client.dart';

import 'memory_vault.dart';

void main() {
  testWidgets(
    'Lampirkan, hapus bukti dan simpan kuitansi PDF melalui pemilih sistem',
    (tester) async {
      const channel = MethodChannel('perumahan/documents');
      const photo =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
      final messenger = tester.binding.defaultBinaryMessenger;
      bool saved = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'pickProof') return base64Decode(photo);
        expect(call.method, 'saveReceipt');
        expect(call.arguments['number'], 13);
        expect(utf8.decode(call.arguments['bytes']), '%PDF-demo');
        saved = true;
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final client = GoClient(
        Uri.parse('https://example.invalid/api/v1'),
        MemoryVault(),
        httpClient: MockClient((request) async {
          expect(
            request.url.path,
            '/api/v1/residentials/estate/dues/abc/receipt',
          );
          return http.Response.bytes(
            utf8.encode('%PDF-demo'),
            200,
            headers: {'content-type': 'application/pdf'},
          );
        }),
      );
      addTearDown(client.dispose);
      String? proof;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TransferPicker(update: (value) => proof = value),
          ),
        ),
      );
      await tester.tap(find.text('Lampirkan bukti transfer'));
      await tester.pumpAndSettle();
      expect(proof, photo);
      await tester.tap(find.text('Hapus lampiran'));
      await tester.pumpAndSettle();
      expect(proof, isNull);
      final context = tester.element(find.byType(TransferPicker));
      await saveReceipt(context, client, 'estate', {
        'id': 'abc',
        'receipt_no': 13,
      });
      expect(saved, isTrue);
    },
  );
}
