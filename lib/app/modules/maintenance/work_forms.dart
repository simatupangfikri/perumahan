import 'package:flutter/material.dart';

import '../../../widgets/entry_form.dart';
import '../../../widgets/finance_view.dart';
import '../../data/maintenance_service.dart';
import '../../data/resident_service.dart';

String? _amount(String raw) {
  final amount = int.tryParse(raw);
  return amount == null || amount < 0 || amount > 999999999999
      ? 'Isi nominal bulat yang valid.'
      : null;
}

Widget _choice(
  String title,
  Map<String, String> items,
  String selected,
  ValueChanged<String> onChange,
) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: DropdownButtonFormField<String>(
      isExpanded: true,
      decoration: InputDecoration(labelText: title),
      initialValue: selected,
      items: [
        for (final e in items.entries)
          DropdownMenuItem(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) {
        if (v != null) onChange(v);
      },
    ),
  );
}

Future<bool> editWork(
  BuildContext context,
  MaintenanceService service,
  RowData data, {
  RowData? ticket,
}) {
  final assets = {
    for (final a in workRows(data, 'assets'))
      if (a['active'] == true) a['id'] as String: "${a['code']} · ${a['name']}",
  };
  Map<String, String> choices(String kind) => {
        '': 'Belum dipilih',
        for (final p in workRows(data, 'providers'))
          if (p['kind'] == kind && p['active'] == true)
            p['id'] as String: "${p['name']} · ${p['specialty']}",
      };
  String asset = ticket?['asset_id'] ?? assets.keys.first;
  String tech = ticket?['technician_id'] ?? '';
  String vendor = ticket?['vendor_id'] ?? '';
  String priority = ticket?['priority'] ?? 'Normal';
  return editEntry(
    context,
    title: ticket == null ? 'Buat tiket' : 'Ubah tiket',
    submit: 'Simpan tiket',
    fields: [
      EntryField(
        'Judul pekerjaan',
        maxLength: 120,
        value: ticket?['title'] ?? '',
      ),
      EntryField(
        'Instruksi kerja',
        maxLength: 1500,
        optional: true,
        lines: 3,
        value: ticket?['detail'] ?? '',
      ),
      EntryField(
        'Tenggat (YYYY-MM-DD)',
        value: ticket?['due'] ?? data['today'],
        validate: (s) => RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)
            ? null
            : 'Gunakan YYYY-MM-DD.',
      ),
      EntryField(
        'Estimasi biaya (Rp)',
        value: (ticket?['estimate'] ?? 0).toString(),
        validate: _amount,
      ),
    ],
    extra: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (ticket == null)
          _choice('Aset', assets, asset, (v) => asset = v)
        else
          ListTile(title: Text(ticket['asset_name'])),
        _choice(
          'Prioritas',
          {
            for (final p in ['Rendah', 'Normal', 'Tinggi', 'Darurat']) p: p,
          },
          priority,
          (v) => priority = v,
        ),
        _choice('Teknisi', choices('technician'), tech, (v) => tech = v),
        _choice('Vendor', choices('vendor'), vendor, (v) => vendor = v),
        const Text('Teknisi yang ditugaskan dapat membaca instruksi kerja.'),
      ],
    ),
    save: (values) => service.saveTicket({
      'title': values[0],
      'detail': values[1],
      'due': values[2],
      'estimate': int.parse(values[3]),
      'asset_id': asset,
      'priority': priority,
      'technician_id': tech,
      'vendor_id': vendor,
    }, ticket: ticket),
  );
}

Future<bool> actOnWork(
  BuildContext context,
  MaintenanceService service,
  RowData ticket,
  String action,
  String today,
) {
  String? photo;
  var serviceOnly = false;
  final cost = action == 'cost' || action == 'complete';
  var category = 'Infrastruktur';
  return editEntry(
    context,
    title: workActions[action]!,
    submit: cost
        ? action == 'complete'
            ? 'Selesaikan dan simpan'
            : 'Catat pengeluaran'
        : 'Konfirmasi',
    fields: [
      EntryField(
        action == 'submit'
            ? 'Hasil pekerjaan'
            : action == 'return' || action == 'cancel'
                ? 'Alasan'
                : 'Catatan',
        optional: action == 'complete' || action == 'start',
        lines: 3,
        maxLength: 600,
      ),
      if (cost)
        EntryField(
          'Biaya aktual (Rp)',
          value: action == 'cost' ? '' : '0',
          validate: (v) => action == 'cost' && int.tryParse(v) == 0
              ? 'Nominal harus positif.'
              : _amount(v),
        ),
    ],
    extra: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          title: Text("#${ticket['number']} · ${ticket['title']}"),
          subtitle: Text(ticket['asset_name']),
        ),
        if (action == 'start' || action == 'submit') ...[
          TransferPicker(
            label: action == 'start'
                ? 'foto sebelum perbaikan'
                : 'foto sesudah perbaikan',
            update: (value) => photo = value,
          ),
          const Text(
            'Untuk tiket laporan warga, pelapor dapat melihat foto dan hasil yang diterima pengelola.',
          ),
        ],
        if (cost) ...[
          _choice(
            'Kategori pengeluaran',
            {
              for (final c in [
                'Infrastruktur',
                'Utilitas',
                'Kebersihan',
                'Keamanan',
                'Administrasi',
                'Lainnya',
              ])
                c: c,
            },
            category,
            (v) => category = v,
          ),
          Text(
            'Biaya tanggal $today (WIB) mengikuti batas persetujuan kas.',
          ),
          if (ticket['materials'] == true)
            StatefulBuilder(
                builder: (context, refresh) => CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                        'Biaya tambahan hanya untuk jasa di luar pembelian barang. Isi 0 saat menyelesaikan tanpa biaya jasa.'),
                    value: serviceOnly,
                    onChanged: (checked) =>
                        refresh(() => serviceOnly = checked == true))),
        ],
      ],
    ),
    save: (values) => service.act(
      ticket,
      action,
      note: values.first,
      photo: photo,
      serviceOnly: serviceOnly,
      amount: cost ? int.parse(values[1]) : null,
      day: cost ? today : null,
      category: cost ? category : null,
    ),
  );
}
