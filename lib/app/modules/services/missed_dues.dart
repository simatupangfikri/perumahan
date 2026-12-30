part of 'community_view.dart';

class _MissedReview extends StatefulWidget {
  const _MissedReview(this.detail, this.month);
  final String detail, month;
  @override
  State<_MissedReview> createState() => _MissedReviewState();
}

class _MissedReviewState extends State<_MissedReview> {
  final api = Get.find<ResidentService>().client;
  final selected = <String>{};
  final query = TextEditingController();
  String get path => '${widget.detail}/missed';
  late Future<RowData> load = fetch();
  bool busy = false;
  String? problem;

  Future<RowData> fetch() async {
    final RowData p;
    try {
      p = await api.get('$path?month=${segment(widget.month)}');
    } on ApiError catch (e) {
      if (e.status == 409) {
        throw const ApiError(
            'Periode tidak lagi tersedia. Kembali ke jadwal dan buka Riwayat keputusan.');
      }
      rethrow;
    }
    if (p['month'] != widget.month ||
        p['version'] is! String ||
        p['targets'] is! List) {
      throw const ApiError(
          'Pratinjau belum lengkap. Perbarui server dan coba lagi.');
    }
    return p;
  }

  void refresh([String? message]) {
    if (!mounted) return;
    query.clear();
    setState(() {
      selected.clear();
      problem = message;
      load = fetch();
    });
  }

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  String targetKey(RowData p, RowData v) =>
      v[p['per_house'] == true ? 'house_id' : 'user_id'] ?? '';

  Future<void> confirm(RowData p, List<RowData> targets) async {
    if (busy) return;
    final recipients = targets
        .where(
            (v) => v['state'] == 'ready' && selected.contains(targetKey(p, v)))
        .toList();
    final keys = recipients.map((v) => targetKey(p, v)).toList();
    final issue = keys.isNotEmpty;
    final reason = await showDialog<String>(
        context: context, builder: (_) => _GapConfirmation(p, recipients));
    if (reason == null || !mounted || busy || !context.isCurrentRoute) return;
    setState(() => busy = true);
    try {
      final outcome = await api.post(path, {
        'month': widget.month,
        'version': p['version'],
        'decision': issue ? 'issued' : 'dismissed',
        'reason': reason,
        'selected': keys,
      });
      if (!mounted) return;
      final count = outcome['created'] as int;
      context.popIfCurrent(issue
          ? '${widget.month} · $count terbit · ${_rupiah.format(count * p['amount'])}'
          : '${widget.month} ditutup tanpa tagihan baru.');
    } catch (e) {
      refresh(e is ApiError && e.status == 409
          ? 'Data berubah. Jika periode masih tersedia, periksa daftar terbaru dan pilih ulang penerima.'
          : '${appError(e)} Periksa riwayat sebelum mencoba lagi.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget review(RowData p) {
    final targets = (p['targets'] as List).cast<RowData>();
    final term = query.text.trim().toLowerCase();
    final filtered = targets
        .where((v) => _targetLabel(v).toLowerCase().contains(term))
        .toList();
    final available = filtered
        .where((v) => v['state'] == 'ready')
        .map((v) => targetKey(p, v))
        .toSet()
      ..remove('');
    final all = available.isNotEmpty && selected.containsAll(available);
    final total = selected.length * (p['amount'] as int);
    return Column(children: [
      Expanded(
          child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              itemCount: filtered.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${p["title"]} · ${widget.month}',
                            style: Theme.of(context).textTheme.titleLarge),
                        Text(
                            '${_billingScope(p)} · ${_rupiah.format(p["amount"])} per ${_billingUnit(p)}'),
                        Text('Jatuh tempo asli ${p["due_date"]} WIB'),
                        const SizedBox(height: 12),
                        const Text(
                            'Daftar ini memakai pembayar aktif saat ini. Cocokkan dengan penghuni pada periode tersebut. Tagihan susulan langsung menjadi tunggakan tanpa pengingat otomatis.'),
                        const Divider(),
                        Text(
                            '${p["ready"]} siap · ${_rupiah.format(p["total"])}',
                            style: Theme.of(context).textTheme.titleMedium),
                        Text(
                            '${p["duplicates"]} sudah ditagih · ${p["missing"]} tanpa pembayar'),
                        if (targets.isNotEmpty) ...[
                          TextField(
                              controller: query,
                              decoration: const InputDecoration(
                                  prefixIcon: Icon(Icons.search),
                                  labelText: 'Cari rumah atau penerima'),
                              onChanged: (_) => setState(() {})),
                          CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(term.isEmpty
                                  ? 'Pilih semua yang siap'
                                  : 'Pilih yang siap dari hasil pencarian'),
                              value: all,
                              onChanged: busy || available.isEmpty
                                  ? null
                                  : (checked) => setState(() {
                                        if (checked == true) {
                                          selected.addAll(available);
                                        } else {
                                          selected.removeAll(available);
                                        }
                                      })),
                        ],
                        if (filtered.isEmpty)
                          Text(targets.isEmpty
                              ? 'Belum ada sasaran tagihan.'
                              : 'Tidak ada hasil pencarian.')
                      ]);
                }
                final v = filtered[i - 1];
                final key = targetKey(p, v);
                final enabled = v['state'] == 'ready' && key.isNotEmpty;
                return CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: enabled && selected.contains(key),
                    title: Text(_targetLabel(v)),
                    subtitle: Text(_targetDescription(v)),
                    onChanged: !enabled || busy
                        ? null
                        : (check) => setState(() {
                              if (check == true) {
                                selected.add(key);
                              } else {
                                selected.remove(key);
                              }
                            }));
              })),
      const Divider(height: 1),
      Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${selected.length} dipilih · ${_rupiah.format(total)}',
                style: Theme.of(context).textTheme.titleMedium),
            if (busy)
              const LinearProgressIndicator()
            else if (selected.isEmpty)
              OutlinedButton(
                  onPressed: () => confirm(p, targets),
                  child: const Text('Tutup tanpa menerbitkan'))
            else
              Row(children: [
                Expanded(
                    child: FilledButton(
                        onPressed: () => confirm(p, targets),
                        child: const Text('Tinjau pilihan'))),
                IconButton(
                    tooltip: 'Hapus semua pilihan',
                    onPressed: () => setState(selected.clear),
                    icon: const Icon(Icons.deselect))
              ])
          ]))
    ]);
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !busy,
      child: Scaffold(
          appBar: AppBar(title: const Text('Pratinjau tagihan'), actions: [
            IconButton(
                onPressed: busy ? null : () => refresh(),
                tooltip: 'Muat ulang pratinjau',
                icon: const Icon(Icons.refresh))
          ]),
          body: SafeArea(
              child: Column(children: [
            if (problem != null)
              Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(problem!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error))),
            Expanded(
                child: RemoteSection(
                    future: load, retry: () => refresh(), builder: review))
          ]))));
}

class _GapConfirmation extends StatefulWidget {
  const _GapConfirmation(this.preview, this.selected);
  final RowData preview;
  final List<RowData> selected;
  @override
  State<_GapConfirmation> createState() => _GapConfirmationState();
}

class _GapConfirmationState extends State<_GapConfirmation> {
  String reason = '';
  @override
  Widget build(BuildContext context) {
    final p = widget.preview;
    final count = widget.selected.length;
    final issuing = count > 0;
    return AlertDialog(
        scrollable: true,
        title:
            Text(issuing ? 'Terbitkan $count tagihan?' : 'Tutup periode ini?'),
        content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${p["title"]} · ${p["month"]}'),
              Text('Jatuh tempo ${p["due_date"]}'),
              Text('Total baru ${_rupiah.format(count * p["amount"])}',
                  style: Theme.of(context).textTheme.titleMedium),
              for (final v in widget.selected) Text(_targetLabel(v)),
              const Divider(),
              Text(issuing
                  ? 'Periode akan ditutup untuk seluruh jadwal. Hanya penerima di atas yang ditagih.'
                  : 'Periode ini akan ditutup tanpa membuat tagihan baru.'),
              const Text(
                  'Keputusan ini final. Tagihan yang sudah ada tetap berlaku.'),
              TextField(
                  decoration: const InputDecoration(
                      labelText: 'Alasan keputusan', hintText: 'Wajib diisi'),
                  maxLength: 300,
                  maxLines: 2,
                  onChanged: (v) => setState(() => reason = v.trim()))
            ]),
        actions: [
          TextButton(
              onPressed: () => context.popIfCurrent(),
              child: const Text('Kembali')),
          FilledButton(
              onPressed: reason.isEmpty || reason.runes.length > 300
                  ? null
                  : () => context.popIfCurrent(reason),
              child:
                  Text(issuing ? 'Terbitkan sekarang' : 'Konfirmasi penutupan'))
        ]);
  }
}

class _DuesDecisionHistory extends StatefulWidget {
  const _DuesDecisionHistory(this.detail, this.schedule);
  final String detail;
  final RowData schedule;
  @override
  State<_DuesDecisionHistory> createState() => _DuesDecisionHistoryState();
}

class _DuesDecisionHistoryState extends State<_DuesDecisionHistory> {
  final api = Get.find<ResidentService>().client;
  int page = 1;
  late Future<RowData> load = fetch();
  Future<RowData> fetch() => api.get('${widget.detail}/history?page=$page');
  void go(int n) => setState(() {
        page = n;
        load = fetch();
      });
  String time(int seconds) => DateFormat('dd/MM/yyyy HH:mm').format(
      DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true)
          .add(const Duration(hours: 7)));
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Riwayat keputusan'), actions: [
        IconButton(
            onPressed: () => go(1),
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh))
      ]),
      body: SafeArea(
          child: RemoteSection<RowData>(
              future: load,
              retry: () => go(page),
              builder: (data) {
                final items = (data['items'] as List).cast<RowData>();
                return ListView(
                    key: ValueKey(page),
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                          '${widget.schedule["title"]} · ${_billingScope(widget.schedule)}',
                          style: Theme.of(context).textTheme.titleMedium),
                      if (items.isEmpty)
                        const Text('Belum ada keputusan periode terlewat.'),
                      for (final item in items)
                        Card(
                            child: ListTile(
                                title: Text(
                                    '${item["month"]} · ${item["decision"] == "issued" ? "${item["created"]} terbit" : "Ditutup tanpa tagihan baru"}'),
                                subtitle: Text(
                                    'Jatuh tempo ${item["due_date"]} · Total terbit ${_rupiah.format(item["amount"] * item["created"])}\n${item["reason"]}\n${item["name"]} · ${time(item["decided"])} WIB'))),
                      if (page > 1 || data['more'] == true)
                        Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                  tooltip: 'Sebelumnya',
                                  onPressed:
                                      page > 1 ? () => go(page - 1) : null,
                                  icon: const Icon(Icons.chevron_left)),
                              Text('Halaman $page'),
                              IconButton(
                                  tooltip: 'Berikutnya',
                                  onPressed: data['more'] == true
                                      ? () => go(page + 1)
                                      : null,
                                  icon: const Icon(Icons.chevron_right))
                            ])
                    ]);
              })));
}
