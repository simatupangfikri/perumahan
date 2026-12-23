import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../widgets/entry_form.dart';
import '../../../widgets/open_link.dart';
import '../../data/gate_service.dart';
import '../../data/resident_service.dart';

Future<bool> sendEmergency(BuildContext context, Estate estate) async {
  final house = estate.houses.firstOrNull;
  final gate = GateService(Get.find<ResidentService>(), estate.id);
  var category = 'Keamanan';
  final phone = estate.details['phone'] as String? ?? '';
  return editEntry(
    context,
    title: 'Minta bantuan darurat',
    submit: 'Kirim permintaan darurat',
    fields: [
      EntryField(
        'Lokasi kejadian',
        value: house == null
            ? ''
            : 'Blok ${house["block"]} No. ${house["house_number"]}',
        maxLength: 200,
      ),
    ],
    extra: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: category,
          decoration: const InputDecoration(labelText: 'Jenis darurat'),
          items: [
            for (final label in [
              'Keamanan',
              'Medis',
              'Kebakaran',
              'Bencana',
              'Lainnya',
            ])
              DropdownMenuItem(value: label, child: Text(label)),
          ],
          onChanged: (v) => category = v!,
        ),
        const SizedBox(height: 12),
        Text(
          'Permintaan dikirim ke petugas dan pengelola ${estate.name}. Aplikasi tidak menghubungi layanan darurat umum.',
        ),
        const Text(
          'Perlu koneksi. Jika belum ada respons, hubungi bantuan langsung.',
        ),
        if (RegExp(r'^\+?[0-9 -]+$').hasMatch(phone))
          TextButton.icon(
            icon: const Icon(Icons.call_outlined),
            onPressed: () => openLink(context, Uri(scheme: 'tel', path: phone)),
            label: Text('Telepon pengelola · $phone'),
          ),
        const SizedBox(height: 12),
      ],
    ),
    save: (values) => gate.raise(category, values.first),
  );
}

// Keep active alarms visible across all four main sections, including after a reconnect.
class EmergencyBanner extends StatefulWidget {
  const EmergencyBanner({super.key, required this.estate, required this.open});
  final Estate estate;
  final VoidCallback open;
  @override
  State<EmergencyBanner> createState() => _EmergencyBannerState();
}

class _EmergencyBannerState extends State<EmergencyBanner> {
  late final gate = GateService(Get.find<ResidentService>(), widget.estate.id);
  late final StreamSubscription<Changes> listener;
  Future<List<RowData>> load() => gate.rows('emergencies?active=1');
  late Future<List<RowData>> data = load();
  @override
  void initState() {
    super.initState();
    listener = gate.service.sync.updates.listen((event) {
      if (mounted &&
          (event.affects('emergencies', widget.estate.id) ||
              event.affects('access'))) {
        setState(() {
          data = load();
        });
      }
    });
  }

  @override
  void dispose() {
    listener.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<RowData>>(
        future: data,
        builder: (context, snapshot) {
          final rows = snapshot.data ?? [];
          if (rows.isEmpty && !snapshot.hasError) {
            return const SizedBox.shrink();
          }
          final waiting = rows.where((r) => r['responded_at'] == '').length;
          return Material(
            color: Theme.of(context).colorScheme.errorContainer,
            child: ListTile(
              leading: const Icon(Icons.sos),
              title: Text(
                snapshot.hasError
                    ? 'Status darurat belum tersedia'
                    : '${rows.length} darurat aktif · ${waiting > 0 ? "$waiting menunggu respons" : "Sedang ditangani"}',
              ),
              onTap: widget.open,
              trailing: const Icon(Icons.chevron_right),
            ),
          );
        },
      );
}
