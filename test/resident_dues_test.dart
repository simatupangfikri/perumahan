import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:perumahan/widgets/resident_dues.dart';

void main() {
  test('Tunggakan berganti tanggal pada tengah malam WIB', () {
    final row = {'due_date': '2024-02-29'};
    expect(overdueDays(row, billingDay(DateTime.utc(2024, 2, 29, 16, 59))), 0);
    final next = billingDay(DateTime.utc(2024, 2, 29, 17));
    expect(overdueDays(row, next), 1);
    expect(overdueDays({...row, 'due_confirmations': {}}, next), 0);
    expect(overdueDays({...row, 'paid_at': '2024-02-28'}, next), 0);
  });
  testWidgets(
    'Penghuni memfilter tunggakan dan tetap dapat mengirim konfirmasi',
    (tester) async {
      tester.view.physicalSize = const Size(340, 820);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final today = billingDay(DateTime.now());
      final date = today
          .subtract(const Duration(days: 12))
          .toIso8601String()
          .substring(0, 10);
      final row = {
        'title': 'Kebersihan',
        'due_date': date,
        'amount': 12000,
        'automatic': true,
        'reminders': true,
        'last_reminder': date,
      };
      var selected = '';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                ResidentDues(
                  rows: [
                    row,
                    {...row, 'title': 'Taman', 'paid_at': date},
                  ],
                  confirm: (item) => selected = item['title'],
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.textContaining('Terlambat 12 hari'), findsOneWidget);
      await tester.tap(find.text('8–30 hari'));
      await tester.pumpAndSettle();
      expect(find.text('Taman'), findsNothing);
      expect(find.text('Iuran bulanan'), findsOneWidget);
      expect(find.textContaining('Pengingat terakhir'), findsOneWidget);
      await tester.tap(find.text('Konfirmasi'));
      expect(selected, 'Kebersihan');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
