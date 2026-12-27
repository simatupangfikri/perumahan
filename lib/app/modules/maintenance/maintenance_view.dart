import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../widgets/complaint_view.dart';
import '../../../widgets/open_link.dart';
import '../../../widgets/remote_section.dart';
import '../../data/maintenance_service.dart';
import '../../data/resident_service.dart';
import '../services/amenity_details.dart';
import '../services/community_view.dart' show openDesk;
import 'work_forms.dart';

class MaintenanceView extends StatefulWidget {
  const MaintenanceView({
    super.key,
    required this.service,
    required this.estate,
    this.record,
  });
  final ResidentService service;
  final Estate estate;
  final String? record;
  @override
  State<MaintenanceView> createState() => _MaintenanceState();
}

class _MaintenanceState extends State<MaintenanceView> {
  late final api = MaintenanceService(widget.service, widget.estate.id);
  late Future<RowData> board = api.board();
  late final StreamSubscription<Changes> sub;
  String tab = 'tickets', query = '', status = '';
  final money = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  static const labels = {
    'tickets': 'Tiket',
    'assets': 'Inventaris',
    'plans': 'Jadwal',
    'technician': 'Teknisi',
    'vendor': 'Vendor',
    'costs': 'Biaya',
  };
  @override
  void initState() {
    super.initState();
    sub = widget.service.sync.updates.listen((e) {
      if (e.affects('maintenance', widget.estate.id) ||
          e.affects('reports', widget.estate.id) ||
          e.affects('access')) {
        reload();
      }
    });
  }

  void reload() {
    if (!mounted) return;
    final next = api.board();
    setState(() {
      board = next;
    });
  }

  @override
  void dispose() {
    sub.cancel();
    super.dispose();
  }

  Future<void> perform(Future<bool> form) async {
    await form;
    reload();
  }

  Future<void> history(RowData ticket) async {
    var items = api.history(ticket['id']);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: StatefulBuilder(
          builder: (context, update) => ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: Text("Riwayat tiket #${ticket['number']}"),
                subtitle: Text(ticket['title']),
              ),
              RemoteSection(
                future: items,
                retry: () => update(() {
                  items = api.history(ticket['id']);
                }),
                builder: (rows) => Column(
                  children: [
                    for (final e in rows)
                      ListTile(
                        title: Text(workEvents[e['action']] ?? e['action']),
                        subtitle: Text(
                          [
                            e['actor'],
                            amenityTime(e['created']),
                            e['note'],
                          ].where((s) => s != '').join('\n'),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget ticketCard(RowData t, RowData data) {
    final owner = data['owner'] == true;
    final overdue =
        workPending(t) && t['due'].toString().compareTo(data['today']) < 0;
    final names = workRows(data, 'providers')
        .where((p) => [t['technician_id'], t['vendor_id']].contains(p['id']))
        .map((p) => p['name'])
        .join(' · ');
    final sum = workRows(data, 'costs')
        .where((c) => c['ticket_id'] == t['id'] && c['void_reason'] == '')
        .fold<int>(0, (a, c) => a + (c['amount'] as int));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "#${t['number']} · ${t['priority']} · ${workStates[t['status']]}",
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Text(t['title'], style: Theme.of(context).textTheme.titleMedium),
            Text("${t['asset_name']} · ${t['location']}"),
            Text(
              "${overdue ? 'Terlambat' : 'Tenggat'} · ${t['due']}",
              style: TextStyle(
                color: overdue ? Theme.of(context).colorScheme.error : null,
              ),
            ),
            if (workPending(t) && (t['deadline'] ?? 0) > 0)
              ReportDeadline(row: t),
            if ((t['detail'] ?? '') != '') Text(t['detail']),
            if ((t['feedback'] ?? '') != '')
              Text(
                "${t['status'] == 'working' ? 'Perlu diperbaiki' : t['status'] == 'cancelled' ? 'Alasan pembatalan' : 'Hasil pekerjaan'} · ${t['feedback']}",
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            if (owner) ...[
              const Divider(),
              Text(names.isEmpty ? 'Belum ditugaskan' : names),
              Text(
                "Estimasi ${money.format(t['estimate'] ?? 0)} · Aktual ${money.format(sum)}",
              ),
            ],
            Wrap(
              spacing: 6,
              children: [
                TextButton(
                  onPressed: () => history(t),
                  child: const Text('Riwayat'),
                ),
                if ((t['photos'] ?? 0) > 0)
                  TextButton.icon(
                    onPressed: () => openTicketPhotos(
                      context,
                      widget.service,
                      widget.estate.id,
                      t,
                    ),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text("Foto pekerjaan (${t['photos']})"),
                  ),
                if (owner && ['open', 'working'].contains(t['status']))
                  TextButton(
                    onPressed: () =>
                        perform(editWork(context, api, data, ticket: t)),
                    child: const Text('Ubah tiket'),
                  ),
                for (final action in availableActions(t, owner))
                  OutlinedButton(
                    onPressed: () => perform(
                      actOnWork(context, api, t, action, data['today']),
                    ),
                    child: Text(workActions[action]!),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget record(String key, RowData r, RowData data) {
    if (key == 'tickets') return ticketCard(r, data);
    final tel = dialNumber(r['phone']);
    final asset = workRows(
      data,
      'assets',
    ).where((a) => a['id'] == r['asset_id']).firstOrNull;
    final detail = switch (key) {
      'assets' => [
          r['code'],
          r['location'],
          r['condition'],
          money.format(r['value']),
          if (r['warranty'] != '') "Garansi hingga ${r['warranty']}",
          r['notes'],
        ],
      'plans' => [
          asset?['name'],
          r['due'],
          r['days'] == 0 ? 'Sekali' : "Setiap ${r['days']} hari",
          r['detail'],
        ],
      'costs' => [
          r['day'],
          r['category'],
          money.format(r['amount']),
          if (r['void_reason'] != '') "Dibatalkan · ${r['void_reason']}",
        ],
      _ => [
          r['specialty'],
          r['contact'],
          r['phone'],
          if (r['contract_end'] != '') "Kontrak hingga ${r['contract_end']}",
          r['notes'],
        ],
    };
    return Card(
      child: ListTile(
        title: Text(r['name'] ?? r['title'] ?? r['description']),
        subtitle: Text(
          [
            if (r['active'] == false) 'Nonaktif',
            ...detail,
          ].where((v) => v != null && v != '').join('\n'),
        ),
        trailing: tel == null
            ? null
            : IconButton(
                icon: const Icon(Icons.call_outlined),
                tooltip: 'Telepon $tel',
                onPressed: () =>
                    openLink(context, Uri(scheme: 'tel', path: tel)),
              ),
      ),
    );
  }

  Widget body(RowData data) {
    final owner = data['owner'] == true;
    final key = owner ? tab : 'tickets';
    final directory = key == 'vendor' || key == 'technician';
    final rows = workRows(data, directory ? 'providers' : key)
        .where(
          (r) =>
              (key != 'tickets' ||
                  widget.record == null ||
                  r['id'] == widget.record) &&
              (!directory || r['kind'] == key) &&
              (key != 'tickets' || status == '' || status == r['status']) &&
              [
                r['title'],
                r['name'],
                r['asset_name'],
                r['code'],
                r['description'],
                r['number'],
                r['location'],
                r['specialty'],
              ].join(' ').toLowerCase().contains(query),
        )
        .toList();
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: 1 + (rows.isEmpty ? 1 : rows.length),
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.estate.name,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (owner)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final e in labels.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(e.value),
                            selected: key == e.key,
                            onSelected: (_) => setState(() {
                              tab = e.key;
                              query = '';
                              status = '';
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
              if (owner &&
                  key == 'tickets' &&
                  workRows(data, 'assets').any((a) => a['active'] == true))
                FilledButton.icon(
                  onPressed: () => perform(editWork(context, api, data)),
                  icon: const Icon(Icons.add),
                  label: const Text('Buat tiket'),
                ),
              const SizedBox(height: 8),
              TextFormField(
                key: ValueKey(key),
                initialValue: query,
                onChanged: (v) =>
                    setState(() => query = v.toLowerCase().trim()),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'Cari data',
                ),
              ),
              if (key == 'tickets')
                DropdownButtonFormField<String>(
                  initialValue: status,
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Semua status'),
                    ),
                    for (final e in workStates.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setState(() => status = v ?? ''),
                ),
              const SizedBox(height: 12),
            ],
          );
        }
        if (rows.isEmpty) {
          return Text(
            key == 'tickets'
                ? 'Belum ada tiket yang sesuai.'
                : 'Belum ada data yang sesuai.',
          );
        }
        return record(key, rows[i - 1], data);
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Operasional'),
          actions: [
            if (widget.estate.role == 'owner' ||
                widget.estate.duty == 'treasurer')
              IconButton(
                  onPressed: () => openDesk(context, widget.estate, 'stock'),
                  tooltip: 'Persediaan dan pengadaan',
                  icon: const Icon(Icons.inventory_2_outlined)),
            IconButton(
              onPressed: reload,
              tooltip: 'Muat ulang',
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: SafeArea(
          child: RemoteSection(future: board, retry: reload, builder: body),
        ),
      );
}
