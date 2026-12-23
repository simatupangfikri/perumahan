import 'dart:typed_data';

import 'resident_service.dart';

class ComplaintService {
  ComplaintService(this.service, this.estate);
  final ResidentService service;
  final String estate;
  String get base => estatePath(estate);
  String get management => '$base/management/reports';
  String report(String id) => '$base/reports/${segment(id)}';

  Future<RowData> history(String id) =>
      service.client.get('${report(id)}/history');
  Future<RowData> quality() => service.client.get('$management/quality');
  Future<List<RowData>> ticketPhotos(String id) =>
      service.client.rows('$base/maintenance/tickets/${segment(id)}/photos');
  Future<Uint8List> photo(String id) async =>
      await service.client.request('GET', '$base/service-photos/${segment(id)}')
          as Uint8List;

  Future<void> rate(String id, int cycle, int stars, String review) async {
    await service.client.post('${report(id)}/rating', {
      'cycle': cycle,
      'stars': stars,
      'review': review,
    });
  }

  Future<void> reopen(
    String id,
    int cycle,
    String reason, {
    String? photo,
  }) async {
    await service.client.post('${report(id)}/reopen', {
      'cycle': cycle,
      'reason': reason,
      if (photo != null) 'photo': photo,
    });
  }

  Future<void> advance(
    String id,
    int cycle,
    String status, {
    String? result,
    String? photo,
  }) async {
    await service.client.request('PUT', '$management/${segment(id)}', {
      'cycle': cycle,
      'status': status,
      if (result != null) 'result': result,
      if (photo != null) 'photo': photo,
    });
  }

  Future<void> saveTarget(RowData target, int hours) async {
    await service.client.request('PUT', '$management/targets', {
      'category': target['category'],
      'hours': hours,
      'revision': target['revision'],
    });
  }
}
