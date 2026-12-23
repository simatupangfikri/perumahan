import 'dart:async';

import 'package:intl/intl.dart';

import '../../data/resident_service.dart';

const reservationLabels = {
  'pending': 'Menunggu persetujuan',
  'approved': 'Disetujui',
  'ongoing': 'Berlangsung',
  'completed': 'Selesai',
  'expired': 'Kedaluwarsa',
  'rejected': 'Ditolak',
  'cancelled': 'Dibatalkan',
};

String amenityTime(String value) {
  final time = DateTime.tryParse(value);
  if (time == null) return '';
  return DateFormat("dd/MM/yyyy HH:mm 'WIB'")
      .format(time.toUtc().add(const Duration(hours: 7)));
}

String slotTime(RowData row) {
  final start = amenityTime(row['starts_at']);
  final end = amenityTime(row['ends_at']);
  if (start.length >= 16 &&
      end.length >= 11 &&
      start.substring(0, 10) == end.substring(0, 10)) {
    return "${start.substring(0, 16)} – ${end.substring(11)}";
  }
  return '$start – $end';
}

String facilityInfo(RowData row) => [
  if ((row['location'] ?? '') != '') row['location'],
  if ((row['capacity'] ?? 0) > 0) "Kapasitas ${row['capacity']} orang",
  if ((row['description'] ?? '') != '') row['description'],
  if (row['active'] == false)
    'Nonaktif'
  else if (row['approval'] == true)
    'Perlu persetujuan pengelola'
  else if (row['approval'] == false)
    'Konfirmasi otomatis',
].join('\n');

String? dialNumber(String? value) {
  final digits = value?.replaceAll(RegExp(r'[ ()-]'), '') ?? '';
  return RegExp(r'^\+?[0-9]{3,16}$').hasMatch(digits) ? digits : null;
}

String pickupSummary(RowData row) {
  const days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
  final labels = (row['weekdays'] as String? ?? '')
      .split(',')
      .map(int.tryParse)
      .whereType<int>()
      .where((d) => d > 0 && d <= 7)
      .map((d) => days[d - 1]);
  final next = amenityTime(row['next_pickup'] ?? '');
  return [
    if (labels.isNotEmpty) "${labels.join(', ')} · ${row['pickup_time']} WIB",
    if (next.isNotEmpty) 'Berikutnya $next',
  ].join('\n');
}

// Refresh when a time-dependent status changes even if no SSE event arrives.
DateTime? nextAmenityChange(List<RowData> rows, DateTime now) {
  DateTime? first;
  void consider(DateTime? at) {
    if (at != null &&
        at.isAfter(now) &&
        (first == null || at.isBefore(first!))) {
      first = at;
    }
  }

  for (final row in rows) {
    if (row['next_pickup'] case final String next) {
      consider(DateTime.tryParse(next)?.add(const Duration(minutes: 1)));
    }
    if (row['status'] == 'cancelled' || row['status'] == 'rejected') continue;
    if (row['starts_at'] case final String start) {
      consider(DateTime.tryParse(start));
    }
    if (row['ends_at'] case final String end) {
      consider(DateTime.tryParse(end));
    }
  }
  return first;
}

class AmenityRefresh {
  Timer? _timer;
  int _version = 0;
  void cancel() {
    _version++;
    _timer?.cancel();
  }

  Future<List<RowData>> watch(
    Future<List<RowData>> source,
    void Function() refresh,
  ) async {
    cancel();
    final version = _version;
    final rows = await source;
    if (version == _version) {
      final now = DateTime.now();
      final next = nextAmenityChange(rows, now);
      if (next != null) {
        _timer = Timer(
          next.difference(now) + const Duration(seconds: 1),
          refresh,
        );
      }
    }
    return rows;
  }
}
