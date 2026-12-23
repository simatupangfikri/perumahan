import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'go_client.dart';

/// Only the main application holds the login token. The Android receiver gets a
/// revocable, read-only delivery credential in a signed, explicit activity call.
class PushService {
  PushService(this.api);
  final GoClient api;
  static const native = MethodChannel('perumahan/notifications');
  final enabled = ValueNotifier(false);
  final busy = ValueNotifier(false);
  final error = ValueNotifier<String?>(null);
  bool get ios => defaultTargetPlatform == TargetPlatform.iOS;
  bool get supported =>
      !kIsWeb && (ios || defaultTargetPlatform == TargetPlatform.android);
  String get _key => 'push_${api.scope}';
  int _revision = 0;
  bool _current(int gen, int rev) =>
      gen == api.generation && rev == _revision && api.signedIn;

  Future<void> restore() async {
    if (!supported || busy.value || !api.signedIn) return;
    final gen = api.generation;
    final rev = ++_revision;
    try {
      final saved = await api.vault.read(_key);
      if (!_current(gen, rev) || saved == null) return;
      enabled.value = true;
      final status = await api.get('/push/device');
      if (!_current(gen, rev)) return;
      if (status['platform'] != saved) {
        enabled.value = false;
        await api.vault.write(_key, null);
        return;
      }
      if (ios) {
        final token = await _appleToken();
        if (_current(gen, rev)) {
          await api.post('/push/device', {
            'platform': 'ios',
            'device_token': token,
          });
        }
      }
    } on Offline {
      // An offline app cannot infer that a registration was revoked.
    } catch (_) {
      if (_current(gen, rev)) {
        error.value =
            'Status push belum dapat diperiksa. Coba lagi saat terhubung.';
      }
    }
  }

  Future<String> _appleToken() async {
    final token = await native
        .invokeMethod<String>('registerApple')
        .timeout(const Duration(seconds: 45));
    if (token == null || token.isEmpty) {
      throw const ApiError(
        'Periksa izin notifikasi dan konfigurasi APNs perangkat.',
      );
    }
    return token;
  }

  Future<void> setEnabled(bool value) async {
    if (!supported || busy.value || !api.signedIn) return;
    final gen = api.generation;
    final rev = ++_revision;
    final key = _key;
    busy.value = true;
    error.value = null;
    bool registered = false;
    try {
      if (!value) {
        await api.request('DELETE', '/push/device');
        if (!_current(gen, rev)) return;
        enabled.value = false;
        await native.invokeMethod<bool>('unpair');
        await api.vault.write(key, null);
        return;
      }
      if (!ios && await native.invokeMethod<bool>('available') != true) {
        throw const ApiError(
          'Pasang Kabar Perumahan dengan versi dan tanda tangan yang sama, lalu coba lagi.',
        );
      }
      final platform = ios ? 'ios' : 'android';
      final token = ios ? await _appleToken() : null;
      if (!_current(gen, rev)) return;
      final registration = await api.post('/push/device', {
        'platform': platform,
        if (token != null) 'device_token': token,
      });
      registered = true;
      if (!_current(gen, rev)) return;
      if (!ios) {
        final accepted = await native.invokeMethod<bool>('pair', {
          'base': api.base.toString(),
          'secret': registration['secret'],
          'cursor': registration['cursor'],
        });
        if (accepted != true) {
          throw const ApiError('Penerima belum diaktifkan.');
        }
      }
      if (!_current(gen, rev)) return;
      await api.vault.write(key, platform);
      if (_current(gen, rev)) enabled.value = true;
    } catch (e) {
      if (!_current(gen, rev)) return;
      error.value = e is ApiError
          ? e.message
          : e is Offline
          ? 'Hubungkan perangkat ke server untuk mengubah push.'
          : 'Push belum dapat diatur. Periksa izin dan koneksi perangkat.';
      if (registered) {
        try {
          await api.request('DELETE', '/push/device');
        } catch (_) {}
        if (_current(gen, rev)) await _disconnect();
      }
    } finally {
      if (_current(gen, rev)) busy.value = false;
    }
  }

  Future<void> _disconnect() async {
    try {
      await native.invokeMethod<bool>('unpair');
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  void signOut() {
    _revision++;
    if (enabled.value || busy.value) unawaited(_disconnect());
    enabled.value = false;
    busy.value = false;
    error.value = null;
  }
}
