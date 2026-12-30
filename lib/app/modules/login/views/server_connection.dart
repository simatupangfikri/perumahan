import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:perumahan/widgets/route_guard.dart';

import '../../../../core/config/api_config.dart';
import '../../../../widgets/qr_reader.dart';
import '../../../data/go_client.dart';

class ServerConnection extends StatefulWidget {
  const ServerConnection({super.key, required this.client});
  final GoClient client;

  @override
  State<ServerConnection> createState() => _ServerConnectionState();
}

class _ServerConnectionState extends State<ServerConnection> {
  late final address = TextEditingController(
    text: widget.client.base.toString(),
  );
  bool busy = false;
  String? error;

  @override
  void dispose() {
    address.dispose();
    super.dispose();
  }

  Future<void> scan(ImageSource source) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1800,
        maxHeight: 1800,
        requestFullMetadata: false,
      );
      if (file == null || !mounted) return;
      final text = await compute(decodeQrText, await file.readAsBytes());
      if (!mounted) return;
      final target = parseDebugServer(text ?? '');
      if (target == null) {
        error = 'QR tidak berisi alamat API lokal yang didukung.';
        return;
      }
      address.text = target.toString();
    } catch (_) {
      error =
          'Gambar QR tidak bisa dibaca. Periksa izin atau masukkan alamat manual.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> connect() async {
    if (busy) return;
    final value = address.text.trim();
    final client = widget.client;
    final target = value == client.defaultBase.toString()
        ? client.defaultBase
        : parseDebugServer(value);
    if (target == null) {
      setState(
        () => error = 'Masukkan alamat lokal beserta port dari menu Koneksi.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (target != client.base) {
        final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
                    title: const Text('Ganti server?'),
                    content: Text(
                        'Tujuan $target\n\nKiriman tertunda tetap di alamat lama. Selesaikan sinkronisasi sebelum berpindah atau kembali ke alamat lama untuk melanjutkan.'),
                    actions: [
                      TextButton(
                          onPressed: () => ctx.popIfCurrent(false),
                          child: const Text('Batal')),
                      FilledButton(
                          onPressed: () => ctx.popIfCurrent(true),
                          child: const Text('Ganti server'))
                    ]));
        if (ok != true || !mounted || !context.isCurrentRoute) return;
      }
      await client.selectDebugServer(target);
      if (mounted) context.popIfCurrent(true);
    } on ApiError catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Alamat gagal disimpan. Coba lagi.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !busy,
        child: Scaffold(
          appBar: AppBar(title: const Text('Koneksi server')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(22),
              children: [
                Text(
                  'Perumahan Server Manager',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Di Mac, buka Koneksi dan pilih jenis perangkat. Foto QR dari panel milik Anda atau masukkan alamat API.',
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: busy ? null : () => scan(ImageSource.camera),
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('Foto QR'),
                    ),
                    TextButton(
                      onPressed: busy ? null : () => scan(ImageSource.gallery),
                      child: const Text('Pilih gambar'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: address,
                  enabled: !busy,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  enableSuggestions: false,
                  maxLines: 3,
                  minLines: 1,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: 'Alamat API',
                  ),
                ),
                TextButton(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                            address.text = widget.client.defaultBase.toString();
                            error = null;
                          }),
                  child: const Text('Gunakan alamat bawaan'),
                ),
                const Text(
                  'Cocokkan alamat dengan panel sebelum menyimpan. Gunakan HTTP hanya untuk akun demo di jaringan tepercaya. Pemeriksaan koneksi tidak mengirim kata sandi.',
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      error!,
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: busy ? null : connect,
                  child: Text(busy ? 'Memproses…' : 'Uji dan simpan alamat'),
                ),
              ],
            ),
          ),
        ),
      );
}
