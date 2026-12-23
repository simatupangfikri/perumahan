import 'package:flutter/material.dart';

import '../app/data/live_sync.dart';
import 'account_security_view.dart';

class NotificationSettings extends StatelessWidget {
  const NotificationSettings({super.key, required this.sync});
  final LiveSync sync;

  @override
  Widget build(BuildContext context) {
    final push = sync.push;
    return ListenableBuilder(
      listenable: Listenable.merge([
        push.enabled,
        push.busy,
        push.error,
        sync.alerts,
      ]),
      builder: (context, _) {
        final enabled = push.enabled.value;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (push.supported)
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('Push saat aplikasi ditutup'),
                      subtitle: Text(
                        push.ios
                            ? 'Terima pemberitahuan melalui layanan push Apple.'
                            : enabled
                                ? 'Pendaftaran aktif. Biarkan Kabar Perumahan berjalan. Jika dihentikan, buka kembali penerima atau matikan lalu aktifkan opsi ini.'
                                : 'Pasang Kabar Perumahan, lalu aktifkan penerima di perangkat ini. Aplikasi pendamping menjaga koneksi ke server.',
                      ),
                      value: enabled,
                      onChanged: push.busy.value ? null : push.setEnabled,
                    ),
                    if (push.busy.value) const LinearProgressIndicator(),
                    if (push.error.value case final message?)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                        child: Text(
                          message,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ListTile(
              leading: const Icon(Icons.tune),
              title: const Text('Kategori notifikasi'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openSecurity(context, sync.api, tab: 2),
            ),
            if (!enabled)
              SwitchListTile(
                title: const Text('Notifikasi perangkat'),
                subtitle: const Text(
                  'Tampilkan saat aplikasi terhubung ke server.',
                ),
                value: sync.alerts.value,
                onChanged: push.busy.value
                    ? null
                    : (value) async {
                        final ok = await sync.toggleAlerts();
                        if (context.mounted && value && !ok) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Periksa izin notifikasi di pengaturan perangkat.',
                              ),
                            ),
                          );
                        }
                      },
              ),
          ],
        );
      },
    );
  }
}
