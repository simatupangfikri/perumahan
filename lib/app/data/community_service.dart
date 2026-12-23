import 'dart:convert';

import 'package:http/http.dart' as http;
import 'resident_service.dart';

extension CommunityService on ResidentService {
  Future<List<RowData>> bulletins(String estate, String kind) =>
      client.rows('${estatePath(estate)}/bulletins?kind=${segment(kind)}');
  Future<List<RowData>> visits(Estate estate) =>
      client.rows('${estatePath(estate.id)}/visits');
  Future<bool> addVisit(String id, String estate, List<String> fields) =>
      sync.outbox.send(estate, 'visits', {
        'id': id,
        'guest_name': fields[0],
        'purpose': fields[1],
        'visit_date': fields[2]
      });
  Future<void> markArrived(String estate, String id) async {
    await client.request(
        'PUT', '${estatePath(estate)}/visits/${segment(id)}/arrival', {});
  }

  Future<List<RowData>> dues(String estate) =>
      client.rows('${estatePath(estate)}/dues');
  Future<void> confirmDue(String estate, String due, String reference,
      {String? proof}) async {
    await client.post('${estatePath(estate)}/dues/${segment(due)}/confirmation',
        {'reference': reference, if (proof != null) 'proof': proof});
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

  Future<List<RowData>> notifications(String estate) async {
    final data = await client.get('${estatePath(estate)}/notifications');
    return [
      for (final row in data['items'])
        {...row, 'unread': row['id'] > data['read_through']}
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
