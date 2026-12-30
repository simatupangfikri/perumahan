part of 'community_view.dart';

Future<bool?> _parts(
    BuildContext context, GoClient api, String estate, RowData due,
    {bool allow = false}) {
  final root = estatePath(estate);
  final path = '/dues/${segment(due["id"])}';
  Future<List<RowData>> load() => api.rows('$root$path/parts');
  var data = load();
  return Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (ctx) => Scaffold(
          appBar: AppBar(title: const Text('Pembayaran bertahap')),
          body: SafeArea(
              child: StatefulBuilder(
                  builder: (context, update) => RemoteSection<List<RowData>>(
                      future: data,
                      retry: () => update(() => data = load()),
                      builder:
                          (items) => ListView(
                                  padding: const EdgeInsets.all(16),
                                  children: [
                                    Text(due['title'],
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge),
                                    for (final r in items)
                                      Card(
                                          child: Padding(
                                              padding: const EdgeInsets.all(12),
                                              child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                        '${_rupiah.format(r["amount"])} · ${r["reference"]}'),
                                                    Text(
                                                        'BAG-${r["number"]} · ${r["day"]} · ${r["reviewer"]}'),
                                                    if (r['has_proof'] == true)
                                                      TextButton(
                                                          onPressed: () async {
                                                            try {
                                                              final bytes = await api
                                                                      .request(
                                                                          'GET',
                                                                          '$root$path/proof?part=${r["number"]}')
                                                                  as Uint8List;
                                                              if (context
                                                                      .mounted &&
                                                                  context
                                                                      .isCurrentRoute) {
                                                                await showDialog<void>(
                                                                    context:
                                                                        context,
                                                                    builder: (d) =>
                                                                        AlertDialog(
                                                                            title:
                                                                                const Text('Bukti transfer'),
                                                                            content: InteractiveViewer(child: Image.memory(bytes)),
                                                                            actions: [
                                                                              TextButton(onPressed: () => d.popIfCurrent(), child: const Text('Tutup'))
                                                                            ]));
                                                              }
                                                            } catch (e) {
                                                              if (context
                                                                      .mounted &&
                                                                  context
                                                                      .isCurrentRoute) {
                                                                ScaffoldMessenger.of(
                                                                        context)
                                                                    .showSnackBar(SnackBar(
                                                                        content:
                                                                            Text(appError(e))));
                                                              }
                                                            }
                                                          },
                                                          child: const Text(
                                                              'Lihat bukti')),
                                                    if (r['reversed_at'] !=
                                                        null)
                                                      Text(
                                                          'Dibatalkan ${r["reversed_by"]} · ${_stamp(r["reversed_at"])} · ${r["reason"]}')
                                                    else ...[
                                                      TextButton(
                                                          onPressed: () =>
                                                              saveReceipt(
                                                                  context,
                                                                  api,
                                                                  estate,
                                                                  due,
                                                                  part: r[
                                                                      'number']),
                                                          child: const Text(
                                                              'Simpan kuitansi PDF')),
                                                      if (allow)
                                                        OutlinedButton(
                                                            onPressed:
                                                                () async {
                                                              final done = await editEntry(
                                                                  context,
                                                                  title:
                                                                      'Batalkan pembayaran?',
                                                                  submit: 'Batalkan pembayaran',
                                                                  extra: Text('${r["reference"]} · ${_rupiah.format(r["amount"])} kembali ke tagihan. Lepas pencocokan dahulu. Periode harus terbuka.'),
                                                                  fields: const [
                                                                    EntryField(
                                                                        'Alasan pembatalan',
                                                                        maxLength:
                                                                            240)
                                                                  ], save:
                                                                      (values) async {
                                                                await api.post(
                                                                    '$root/management$path/parts/reverse',
                                                                    {
                                                                      'number':
                                                                          r['number'],
                                                                      'reason':
                                                                          values
                                                                              .first
                                                                    });
                                                              });
                                                              if (done &&
                                                                  context
                                                                      .mounted) {
                                                                context
                                                                    .popIfCurrent(
                                                                        true);
                                                              }
                                                            },
                                                            child: const Text(
                                                                'Batalkan pembayaran'))
                                                    ]
                                                  ])))
                                  ])))))));
}
