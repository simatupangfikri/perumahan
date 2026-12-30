part of 'community_view.dart';

void openPaymentList(BuildContext context, Estate estate) {
  if (!estate.canSeeDues) return;
  Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _ManagementList(estate: estate, topic: 'dues')));
}

class PaymentReview extends StatefulWidget {
  const PaymentReview(
      {super.key,
      required this.estate,
      required this.row,
      required this.service});
  final Estate estate;
  final RowData row;
  final ResidentService service;
  @override
  State<PaymentReview> createState() => _PaymentReviewState();
}

class _PaymentReviewState extends State<PaymentReview> {
  bool busy = false;
  String? error;
  final reason = TextEditingController();
  late final Future<Uint8List> image = loadImage();

  Future<Uint8List> loadImage() async {
    final path =
        '${estatePath(widget.estate.id)}/dues/${segment(widget.row["id"])}/proof';
    return await widget.service.client.request('GET', path) as Uint8List;
  }

  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  Future<void> decide(bool approve) async {
    if (busy) return;
    final row = widget.row;
    final amount = row['proposed'] ?? row['amount'];
    final remaining = row['amount'] - amount;
    if (!approve && reason.text.trim().isEmpty) {
      setState(() => error = 'Isi alasan penolakan terlebih dahulu.');
      return;
    }
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title:
                    Text(approve ? 'Setujui pembayaran?' : 'Tolak pembayaran?'),
                content: Text(
                    '${row["name"]} · ${row["title"]}\nTransfer ${_rupiah.format(amount)}\nSisa jika disetujui ${_rupiah.format(remaining)}\n${approve ? "Persetujuan akan mencatat pemasukan dan menerbitkan kuitansi." : reason.text.trim()}'),
                actions: [
                  TextButton(
                      onPressed: () => ctx.popIfCurrent(false),
                      child: const Text('Batal')),
                  FilledButton(
                      onPressed: () => ctx.popIfCurrent(true),
                      child: Text(approve
                          ? remaining > 0
                              ? 'Terima sebagian'
                              : 'Tandai lunas'
                          : 'Kirim penolakan')),
                ]));
    if (!mounted || confirmed != true || !context.isCurrentRoute || busy) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.service.reviewPayment(
          widget.estate.id, row, approve, approve ? '' : reason.text);
      if (!mounted || !context.isCurrentRoute) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(approve ? 'Pembayaran disetujui.' : 'Pembayaran ditolak.')));
      context.popIfCurrent();
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e is ApiError && e.status == 409
              ? 'Pembayaran telah berubah. Kembali untuk memuat ulang.'
              : appError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.service.client.signedIn) return const SizedBox.shrink();
    final r = widget.row;
    final payment = r['due_confirmations'];
    final own = r['user_id'] == widget.service.client.userId;
    final review = payment != null &&
        r['paid_at'] == null &&
        !own &&
        widget.estate.canSeeDues &&
        widget.estate.duty != 'auditor';
    return PopScope(
        canPop: !busy,
        child: Scaffold(
            appBar: AppBar(title: const Text('Rincian iuran')),
            body: SafeArea(
                child: ListView(padding: const EdgeInsets.all(20), children: [
              Text(r['title'], style: Theme.of(context).textTheme.titleLarge),
              Text('${r["name"]} · ${r["unit"] ?? r["houses"] ?? ""}'),
              Text(
                  '${_rupiah.format(r["paid_at"] == null ? r["amount"] : r["total"] ?? r["amount"])} · ${dueStatus(r)}'),
              if ((r['part_paid'] ?? 0) > 0)
                Text(
                    'Total ${_rupiah.format(r["total"])} · Bertahap ${_rupiah.format(r["part_paid"])} · ${r["paid_at"] == null ? "Sisa" : "Pelunasan"} ${_rupiah.format(r["amount"])}'),
              if (payment != null && r['paid_at'] == null)
                Text(
                    'Transfer ${_rupiah.format(r["proposed"] ?? r["amount"])}'),
              if ((r['part_count'] ?? 0) > 0)
                OutlinedButton(
                    onPressed: () async {
                      final changed = await _parts(
                          context, widget.service.client, widget.estate.id, r,
                          allow: !own &&
                              payment == null &&
                              r['paid_at'] == null &&
                              widget.estate.canSeeDues &&
                              widget.estate.duty != 'auditor');
                      if (changed == true && context.mounted) {
                        context.popIfCurrent();
                      }
                    },
                    child: const Text('Riwayat pembayaran bertahap')),
              Text('Jatuh tempo ${r["due_date"]}'),
              if (payment != null)
                SelectableText('Referensi ${payment["reference"]}'),
              if (review)
                const Text(
                    'Untuk transfer gabungan, periksa total semua tagihan dengan referensi ini sebelum menyetujui masing-masing pembayaran.'),
              if (r['has_proof'] == true)
                FutureBuilder<Uint8List>(
                    future: image,
                    builder: (context, s) {
                      if (s.hasError) {
                        return const Text(
                            'Gagal membaca bukti. Kembali dan buka ulang pembayaran.');
                      }
                      if (!s.hasData) return const LinearProgressIndicator();
                      return InteractiveViewer(
                          maxScale: 5,
                          child: Image.memory(s.data!,
                              height: 300, fit: BoxFit.contain));
                    }),
              if (r['receipt_no'] != null)
                OutlinedButton.icon(
                    onPressed: () => saveReceipt(
                        context, widget.service.client, widget.estate.id, r),
                    icon: const Icon(Icons.download),
                    label: const Text('Simpan kuitansi PDF')),
              if (own && payment != null && r['paid_at'] == null)
                const Text('Iuran pribadi harus diperiksa oleh pengurus lain.'),
              if (review) ...[
                const SizedBox(height: 16),
                TextField(
                    controller: reason,
                    maxLength: 500,
                    enabled: !busy,
                    decoration: const InputDecoration(
                        labelText: 'Alasan jika ditolak',
                        border: OutlineInputBorder())),
                if (error != null)
                  Text(error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                if (busy) const LinearProgressIndicator(),
                Wrap(spacing: 10, children: [
                  OutlinedButton(
                      onPressed: busy ? null : () => decide(false),
                      child: const Text('Tolak')),
                  FilledButton(
                      onPressed: busy ? null : () => decide(true),
                      child: const Text('Setujui')),
                ])
              ]
            ]))));
  }
}
