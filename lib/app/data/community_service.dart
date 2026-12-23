import 'dart:convert';

import 'package:http/http.dart' as http;
import 'resident_service.dart';

extension CommunityService on ResidentService {
  Future<List<RowData>> bulletins(String estate, String kind) =>
      client.rows('${estatePath(estate)}/bulletins?kind=${segment(kind)}');
  Future<bool> addVisit(String id, String estate, List<String> fields) =>
      sync.outbox.send(estate, 'visits', {
        'id': id,
        'guest_name': fields[0],
        'purpose': fields[1],
        'visit_date': fields[2],
        if (fields.length > 3 && fields[3].isNotEmpty) 'plate': fields[3],
        if (fields.length > 4 && fields[4].isNotEmpty)
          'vehicle_type': fields[4],
      });
  Future<List<RowData>> dues(String estate) =>
      client.rows('${estatePath(estate)}/dues');
  Future<void> confirmDue(String estate, String due, String reference,
      {String? proof}) async {
    await client.post('${estatePath(estate)}/dues/${segment(due)}/confirmation',
        {'reference': reference, if (proof != null) 'proof': proof});
  }

  Future<List<RowData>> facilities(String estate) =>
      client.rows('${estatePath(estate)}/facilities');
  Future<List<RowData>> reservations(String estate) =>
      client.rows('${estatePath(estate)}/reservations');
  Future<void> reviewReservation(
      String estate, String id, String status, String reason) async {
    await client.request(
        'PUT',
        '${estatePath(estate)}/management/reservations/${segment(id)}',
        {'status': status, 'reason': reason});
  }

  Future<List<RowData>> slots(String estate) =>
      client.rows('${estatePath(estate)}/slots');
  Future<void> bookSlot(String estate, String slot) async {
    await client
        .post('${estatePath(estate)}/slots/${segment(slot)}/booking', {});
  }

  Future<void> cancelBooking(String estate, String slot) async {
    await client.request(
        'DELETE', '${estatePath(estate)}/slots/${segment(slot)}/booking');
  }

  Future<List<RowData>> discussions(String estate, String? thread) {
    final query = thread == null ? '' : '?parent_id=${segment(thread)}';
    return client.rows('${estatePath(estate)}/posts$query');
  }

  Future<bool> post(String id, String estate, String? thread, String? title,
          String body) =>
      sync.outbox.send(estate, 'posts', {
        'id': id,
        if (thread != null) 'parent_id': thread,
        if (title != null) 'title': title,
        'body': body
      });

  Future<List<RowData>> priorities(String estate) =>
      client.rows('${estatePath(estate)}/priorities');

  Future<void> readOne(String estate, int id) async {
    await client.request('PUT', '${estatePath(estate)}/notifications/read',
        {'id': id});
  }

  Future<List<RowData>> notifications(String estate) async {
    final data = await client.get('${estatePath(estate)}/notifications');
    return [
      for (final row in data['items'])
        {...row, 'unread': row['read'] != true && row['id'] > data['read_through']}
    ];
  }

  Future<int> unread(String estate) async =>
      (await notifications(estate)).where((e) => e['unread'] == true).length;
  Future<void> markRead(String estate, int through) async {
    await client.request('PUT', '${estatePath(estate)}/notifications/read',
        {'through': through});
  }
}

String dueStatus(RowData due) => due['paid_at'] != null
    ? 'Lunas'
    : due['due_confirmations'] != null
        ? 'Menunggu verifikasi'
        : 'Belum dibayar';

Future<List<RowData>> weatherForecast(String code,
    {http.Client? client}) async {
  final url =
      Uri.https('api.bmkg.go.id', '/publik/prakiraan-cuaca', {'adm4': code});
  const headers = {'Accept': 'application/json', 'User-Agent': 'Perumahan/1.0'};
  final response = await (client?.get(url, headers: headers) ??
          http.get(url, headers: headers))
      .timeout(const Duration(seconds: 15));
  if (response.statusCode != 200) {
    throw const FormatException('Prakiraan tidak tersedia.');
  }
  final data = jsonDecode(utf8.decode(response.bodyBytes)) as RowData;
  final now = DateTime.now().toUtc();
  return [
    for (final location in data['data'] as List)
      for (final day in location['cuaca'] as List)
        for (final row in day as List)
          if (DateTime.parse("${row['utc_datetime']}Z")
              .add(const Duration(hours: 3))
              .isAfter(now))
            {
              ...row as RowData,
              'village': location['lokasi']?['desa'] ?? data['lokasi']?['desa']
            },
  ];
}
