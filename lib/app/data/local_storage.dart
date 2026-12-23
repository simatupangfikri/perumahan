import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class Vault {
  Future<String?> read(String key);
  Future<void> write(String key, String? value);
}

class DeviceVault implements Vault {
  final _store = const FlutterSecureStorage();
  @override
  Future<String?> read(String key) => _store.read(key: key);
  @override
  Future<void> write(String key, String? value) => value == null
      ? _store.delete(key: key)
      : _store.write(key: key, value: value);
}
