import 'package:flutter_test/flutter_test.dart';
import 'package:perumahan/app/modules/cctv/views/cctv_view.dart';
import 'package:perumahan/app/modules/services/amenity_details.dart';

void main() {
  test('Muat ulang saat slot mulai, selesai atau menit angkut berakhir', () {
    final entries = [
      {'next_pickup': '2030-01-06T08:30:00+07:00'},
      {'starts_at': '2030-01-06T01:00:00Z', 'ends_at': '2030-01-06T02:00:00Z'},
      {'starts_at': '2030-01-06T00:59:59Z', 'status': 'cancelled'},
    ];
    DateTime? nextAt(int hour, int minute) =>
        nextAmenityChange(entries, DateTime.utc(2030, 1, 6, hour, minute));
    expect(nextAt(0, 55), DateTime.utc(2030, 1, 6, 1));
    expect(nextAt(1, 30), DateTime.utc(2030, 1, 6, 1, 31));
    expect(nextAt(1, 31), DateTime.utc(2030, 1, 6, 2));
    expect(nextAt(2, 0), isNull);
  });
  test('Waktu penggunaan dan pengangkutan ditampilkan dalam WIB', () {
    expect(
      slotTime({
        'starts_at': '2030-01-05T16:00:00Z',
        'ends_at': '2030-01-05T17:15:00Z',
      }),
      '05/01/2030 23:00 WIB – 06/01/2030 00:15 WIB',
    );
    expect(
      slotTime({
        'starts_at': '2030-01-05T01:00:00Z',
        'ends_at': '2030-01-05T03:00:00Z',
      }),
      '05/01/2030 08:00 – 10:00 WIB',
    );
    expect(
      pickupSummary({
        'weekdays': '1,7',
        'pickup_time': '07:30',
        'next_pickup': '2030-01-06T07:30:00+07:00',
      }),
      'Senin, Minggu · 07:30 WIB\nBerikutnya 06/01/2030 07:30 WIB',
    );
    expect(pickupSummary({}), isEmpty);
  });

  test('Tombol panggilan dan siaran menyaring tautan impor lama', () {
    expect(dialNumber('+62 (21) 555-0101'), '+62215550101');
    expect(dialNumber('021#*'), isNull);
    expect(
      cameraLink({
        'is_online': true,
        'stream_url': 'https://user:pass@example.test/live',
      }),
      isNull,
    );
    expect(
      cameraLink({
        'is_online': false,
        'stream_url': 'https://example.test/live',
      }),
      isNull,
    );
    expect(
      cameraLink({'is_online': true, 'stream_url': 'https://example.test/live'})
          ?.host,
      'example.test',
    );
  });
}
