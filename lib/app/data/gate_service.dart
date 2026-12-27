import 'dart:typed_data';

import 'resident_service.dart';

class GateService {
  GateService(this.service, String estate) : base = estatePath(estate);
  final ResidentService service;
  final String base;
  Future<RowData> patrols() => service.client.get('$base/patrols');
  Future<RowData> pointCode(String id) =>
      service.client.get('$base/patrols/${segment(id)}/code');
  Future<Uint8List> patrolPhoto(String id) async =>
      await service.client.request('GET', '$base/patrols/${segment(id)}/image')
          as Uint8List;
  Future<List<RowData>> rows(String topic) =>
      service.client.rows('$base/$topic');
  Future<RowData> create(String topic, RowData body) =>
      service.client.post('$base/$topic', body);
  Future<void> update(
    String topic,
    String id,
    String action, {
    String note = '',
    String code = '',
  }) async {
    final path = '$base/$topic/${segment(id)}';
    await service.client.request(
      'PUT',
      topic == 'visits' ? '$path/$action' : path,
      {
        if (topic != 'visits') 'action': action,
        if (note.isNotEmpty) 'note': note,
        if (code.isNotEmpty) 'code': code,
      },
    );
  }

  Future<RowData> check(String code) => create('visits/check', {'code': code});
  // Deliberately bypass the offline outbox for all SOS and gate transitions.
  Future<void> raise(String category, String location) async {
    try {
      await create('emergencies', {'category': category, 'location': location});
    } on Offline {
      throw const ApiError(
        'Pengiriman belum terkonfirmasi. Hubungi bantuan langsung dan periksa status darurat saat tersambung.',
      );
    }
  }
}
