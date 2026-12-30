import 'package:flutter/material.dart';
import '../app/data/resident_service.dart';
import 'route_guard.dart';

class SyncStatus extends StatelessWidget {
  const SyncStatus(this.sync, {super.key});
  final LiveSync sync;
  Future<void> openQueue(BuildContext context) async {
    final queue = sync.outbox;
    final generation = sync.api.generation;
    bool active() => sync.api.signedIn && generation == sync.api.generation;
    final items = await queue.list();
    if (!context.mounted || !context.isCurrentRoute || !active()) return;
    await showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        builder: (context) => StatefulBuilder(
            builder: (context, refresh) => ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text('Menunggu sinkronisasi',
                          style: Theme.of(context).textTheme.titleLarge),
                      const Text(
                          'Kiriman tersimpan di perangkat ini. Pengiriman akan dicoba kembali secara otomatis saat terhubung.'),
                      for (final item in items)
                        ListTile(
                            title: Text(
                                item['body']['title'] ??
                                    item['body']['guest_name'] ??
                                    item['body']['body'],
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis),
                            subtitle: Text(item['problem'] as String? ??
                                switch (item['topic']) {
                                  'reports' => 'Laporan',
                                  'visits' => 'Tamu',
                                  _ => 'Forum'
                                }),
                            trailing: IconButton(
                                tooltip: 'Hapus dari antrean',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () async {
                                  final confirmed = await showDialog<bool>(
                                      context: context,
                                      builder: (c) => AlertDialog(
                                              title: const Text(
                                                  'Hapus kiriman dari perangkat?'),
                                              actions: [
                                                TextButton(
                                                    onPressed: () =>
                                                        c.popIfCurrent(),
                                                    child: const Text('Batal')),
                                                TextButton(
                                                    onPressed: () =>
                                                        c.popIfCurrent(true),
                                                    child: const Text('Hapus')),
                                              ]));
                                  if (confirmed != true ||
                                      !context.mounted ||
                                      !context.isCurrentRoute ||
                                      !active()) {
                                    return;
                                  }
                                  await queue.remove(item['body']['id']);
                                  if (context.mounted && active()) {
                                    refresh(() => items.remove(item));
                                  }
                                })),
                      FilledButton(
                          onPressed: () {
                            if (!active() || !context.popIfCurrent()) return;
                            sync.retryPending();
                            if (!sync.connected.value) sync.start();
                          },
                          child: const Text('Coba sinkronkan')),
                    ])));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: Listenable.merge(
          [sync.connected, sync.outbox.pending, sync.outbox.problem]),
      builder: (context, _) {
        final pending = sync.outbox.pending.value;
        final connected = sync.connected.value;
        final error = sync.outbox.problem.value;
        return Material(
            color: connected && pending == 0
                ? const Color(0xFFE0F2EA)
                : const Color(0xFFFFF1D6),
            child: InkWell(
                onTap: pending > 0
                    ? () => openQueue(context)
                    : connected
                        ? null
                        : sync.start,
                child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                    child: Row(children: [
                      Icon(
                          connected
                              ? Icons.cloud_done_outlined
                              : Icons.cloud_off_outlined,
                          size: 17),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(
                              pending > 0
                                  ? '$pending kiriman tertunda${error == null ? '' : ' · $error'}'
                                  : connected
                                      ? 'Terhubung · Pembaruan otomatis'
                                      : 'Menghubungkan kembali…',
                              style: Theme.of(context).textTheme.bodySmall)),
                      if (pending > 0)
                        const Icon(Icons.chevron_right, size: 18)
                      else if (!connected)
                        const Icon(Icons.refresh, size: 18)
                    ]))));
      });
}
