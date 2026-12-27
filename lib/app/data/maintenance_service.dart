import 'resident_service.dart';

class MaintenanceService {
  MaintenanceService(this.service, String estate) : base = estatePath(estate);
  final ResidentService service;
  final String base;

  Future<RowData> board() => service.client.get('$base/maintenance');
  Future<List<RowData>> history(String id) =>
      service.client.rows('$base/maintenance/tickets/${segment(id)}/history');
  Future<void> saveTicket(RowData job, {RowData? ticket}) async {
    final path = '$base/management/maintenance/tickets';
    if (ticket == null) {
      await service.client.post(path, job);
    } else {
      await service.client.request('PUT', '$path/${segment(ticket['id'])}', {
        ...job,
        'revision': ticket['revision'],
      });
    }
  }

  // Work and financial transitions require an online revision check.
  Future<void> act(
    RowData ticket,
    String action, {
    String note = '',
    int? amount,
    String? day,
    String? category,
    String? photo,
    bool serviceOnly = false,
  }) async {
    await service.client.request(
      'PUT',
      '$base/maintenance/tickets/${segment(ticket['id'])}/status',
      {
        'revision': ticket['revision'],
        'action': action,
        'note': note,
        if (serviceOnly) 'service_only': true,
        if (photo != null) 'photo': photo,
        if (amount != null) 'amount': amount,
        if (day != null) 'day': day,
        if (category != null) 'category': category,
      },
    );
  }
}

List<RowData> workRows(RowData data, String key) =>
    (data[key] as List? ?? const []).cast<RowData>();
const workStates = {
  'open': 'Terbuka',
  'working': 'Dikerjakan',
  'review': 'Perlu diperiksa',
  'done': 'Selesai',
  'cancelled': 'Dibatalkan',
};
const workActions = {
  'start': 'Mulai pekerjaan',
  'submit': 'Kirim hasil',
  'return': 'Kembalikan',
  'complete': 'Terima hasil',
  'cancel': 'Batalkan tiket',
  'cost': 'Tambah biaya',
};
const workEvents = {
  'materials': 'Mutasi suku cadang',
  'quote': 'Penawaran vendor',
  'start': 'Pekerjaan dimulai',
  'submit': 'Hasil dikirim',
  'return': 'Dikembalikan',
  'complete': 'Hasil diterima',
  'cancel': 'Dibatalkan',
  'cost': 'Biaya ditambahkan',
  'void': 'Transaksi dibatalkan',
  'create': 'Tiket dibuat',
  'schedule': 'Tiket terjadwal',
  'edit': 'Penugasan diperbarui',
};

bool workPending(RowData t) =>
    t['status'] != 'done' && t['status'] != 'cancelled';

List<String> availableActions(RowData ticket, bool owner) {
  final status = ticket['status'];
  final assigned = (ticket['technician_id'] ?? '') != '' ||
      (ticket['vendor_id'] ?? '') != '';
  return [
    if (status == 'open' && (!owner || assigned)) 'start',
    if (status == 'working') 'submit',
    if (owner && status == 'review') ...['complete', 'return'],
    if (owner && workPending(ticket)) 'cancel',
    if (owner && status == 'done') 'cost',
  ];
}
