part of 'home_view.dart';

class _Greeting extends StatelessWidget {
  const _Greeting(this.name, this.estate, this.unread);
  final String name;
  final Estate estate;
  final Future<int> unread;

  @override
  Widget build(BuildContext context) => DecoratedBox(
      decoration: BoxDecoration(
          color: const Color(0xffe1f1e6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xffd1e8da))),
      child: Stack(children: [
        Positioned.fill(
            child: Align(
                alignment: Alignment.bottomRight,
                child: FractionallySizedBox(
                    widthFactor: .48,
                    child: ClipRRect(
                        borderRadius: const BorderRadius.only(
                            bottomRight: Radius.circular(20)),
                        child: Image.asset('assets/kawasan.png',
                            excludeFromSemantics: true))))),
        Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 12, 16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      const Text('Selamat Datang,',
                          style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 13,
                              color: Color(0xff386453))),
                      Text(name,
                          style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                              color: Color(0xff103e32))),
                    ])),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                    tooltip: 'Notifikasi',
                    style: IconButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xff176b55)),
                    onPressed: () => openCommunity(
                        context, estate, CommunityMenu.notifications),
                    icon: FutureBuilder<int>(
                        future: unread,
                        builder: (context, snapshot) => Badge.count(
                            count: snapshot.data ?? 0,
                            isLabelVisible: (snapshot.data ?? 0) > 0,
                            child: const Icon(Icons.notifications_none)))),
              ]),
              const SizedBox(height: 10),
              FractionallySizedBox(
                  widthFactor: .55,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_role(estate),
                            style: const TextStyle(
                                color: Color(0xff176b55),
                                fontSize: 13,
                                fontWeight: FontWeight.w700)),
                        Text(estate.name,
                            style: const TextStyle(
                                color: Color(0xff355d4f), fontSize: 13)),
                      ]))
            ])),
      ]));
}

class _QuickGrid extends StatelessWidget {
  const _QuickGrid(this.items);
  final List<_MenuItem> items;
  static const colors = [
    Color(0xff176b55),
    Color(0xff3168b4),
    Color(0xff995909),
    Color(0xff7343a9)
  ];
  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, bounds) {
        final large = MediaQuery.textScalerOf(context).scale(14) > 19;
        final columns = large
            ? (bounds.maxWidth > 530 ? 2 : 1)
            : (bounds.maxWidth >= 660 ? 4 : 2);
        Widget tile(int i) {
          final color = colors[i % colors.length];
          final action = items[i];
          return Expanded(
              child: Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                      side: const BorderSide(color: Color(0xffdde9e2))),
                  child: InkWell(
                      borderRadius: BorderRadius.circular(15),
                      onTap: () => action.open(context),
                      child: Container(
                          constraints: const BoxConstraints(minHeight: 68),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 10),
                          child: Row(children: [
                            Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                    color: color.withValues(alpha: .1),
                                    borderRadius: BorderRadius.circular(11)),
                                child:
                                    Icon(action.icon, color: color, size: 20)),
                            const SizedBox(width: 8),
                            Expanded(
                                child: Text(action.label,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        height: 1.3,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xff1c392f)))),
                          ])))));
        }

        return Column(children: [
          for (int start = 0; start < items.length; start += columns) ...[
            if (start > 0) const SizedBox(height: 10),
            IntrinsicHeight(
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                  for (int i = start;
                      i < start + columns && i < items.length;
                      i++) ...[
                    if (i > start) const SizedBox(width: 10),
                    tile(i),
                  ]
                ])),
          ],
        ]);
      });
}

class _AdminOverview extends StatefulWidget {
  const _AdminOverview({super.key});
  @override
  State<_AdminOverview> createState() => _AdminOverviewState();
}

class _AdminOverviewState extends State<_AdminOverview> {
  final client = Get.find<GoClient>();
  late Future<RowData> overview = client.get('/admin/overview');
  void reload() => setState(() => overview = client.get('/admin/overview'));
  static const stats = {
    'estates': ('Perumahan', Icons.apartment_outlined),
    'houses': ('Rumah', Icons.house_outlined),
    'users': ('Akun terverifikasi', Icons.people_outline),
    'sessions': ('Sesi aktif', Icons.devices_outlined),
    'failed_logins': ('Login gagal', Icons.lock_outline),
    'retrying': ('Notifikasi menunggu', Icons.notifications_none),
  };
  @override
  Widget build(BuildContext context) => Center(
      child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(padding: const EdgeInsets.all(20), children: [
            Text('Dasbor admin platform',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 14),
            RemoteSection(
                future: overview,
                retry: reload,
                builder: (data) => Card(
                        child: Column(children: [
                      for (final entry in stats.entries)
                        ListTile(
                            leading: Icon(entry.value.$2),
                            title: Text(entry.value.$1),
                            trailing: Text('${data[entry.key] ?? '–'}')),
                    ]))),
            TextButton.icon(
                onPressed: reload,
                icon: const Icon(Icons.refresh),
                label: const Text('Perbarui ringkasan')),
            OutlinedButton.icon(
                onPressed: () => openSecurity(context, client),
                icon: const Icon(Icons.lock_outline),
                label: const Text('Keamanan akun')),
            TextButton(
                onPressed: () => Get.find<HomeController>().invite(context),
                child: const Text('Terima undangan')),
          ])));
}
