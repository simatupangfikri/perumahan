import 'go_client.dart';

class AccountSecurity {
  AccountSecurity(this.api);
  final GoClient api;
  static const categories = <String, String>{
    'bulletins': 'Pengumuman',
    'dues': 'Iuran warga',
    'reports': 'Laporan',
    'visits': 'Kunjungan tamu',
    'vehicles': 'Kendaraan',
    'shifts': 'Jadwal piket',
    'reservations': 'Reservasi fasilitas',
    'maintenance': 'Tiket pekerjaan',
    'finance': 'Tindak lanjut kewajiban',
    'posts': 'Forum warga',
  };
  Future<List<RowData>> devices() => api.rows('/me/devices');
  Future<void> probe(String id) async {
    await api.request('POST', '/me/devices/${segment(id)}/test', {});
  }

  Future<void> rename(String id, String nickname) async {
    await api
        .request('PUT', '/me/devices/${segment(id)}', {'nickname': nickname});
  }

  Future<void> revoke(String id) async {
    await api.request('DELETE', '/me/devices/${segment(id)}');
  }

  Future<RowData> activity(int before) =>
      api.get('/me/activity${before == 0 ? '' : '?before=$before'}');
  Future<RowData> preferences() => api.get('/me/notifications');
  Future<void> setCategory(String topic, bool enabled) async {
    await api.request(
        'PUT', '/me/notifications/${segment(topic)}', {'enabled': enabled});
  }
}
