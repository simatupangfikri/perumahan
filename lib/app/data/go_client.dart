import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import 'local_storage.dart';

typedef RowData = Map<String, dynamic>;
String segment(String id) {
  if (id.isEmpty || id == '.' || id == '..') {
    throw const ApiError('ID tidak valid.');
  }
  return Uri.encodeComponent(id);
}

String estatePath(String id) => '/residentials/${segment(id)}';

class ApiError implements Exception {
  const ApiError(this.message, [this.status = 0]);
  final String message;
  final int status;
}

class SecondStepRequired extends ApiError {
  const SecondStepRequired()
      : super('Masukkan kode dari autentikator atau kode pemulihan.');
}

class Offline implements Exception {
  const Offline();
}

class GoClient {
  GoClient(
    this.defaultBase,
    this.vault, {
    http.Client? httpClient,
    this.streamClient = http.Client.new,
  }) : _http = httpClient ?? http.Client();
  final Uri defaultBase;
  Uri? _override;
  Uri get base => _override ?? defaultBase;
  String get _serverKey =>
      'debug_server_${Uri.encodeComponent(defaultBase.toString())}';
  final Vault vault;
  final http.Client _http;
  final http.Client Function() streamClient;
  final _session = StreamController<bool>.broadcast();
  Stream<bool> get session => _session.stream;
  String? _token;
  String? _uid;
  int _generation = 0;
  int get generation => _generation;
  bool get signedIn => _token != null;
  String get userId => _uid ?? (throw const ApiError('Masuk kembali.', 401));
  String get _sessionKey => 'session_${Uri.encodeComponent(base.toString())}';
  String get scope => '${_sessionKey}_${Uri.encodeComponent(userId)}';
  Uri url(String path) => Uri.parse('$base$path');
  Map<String, String> get headers => {
        'Accept': 'application/json',
        'X-Device-Platform': defaultTargetPlatform.name.toLowerCase(),
        if (signedIn) 'Authorization': 'Bearer $_token',
      };

  Future<void> selectDebugServer(Uri target) async {
    if (!kDebugMode ||
        signedIn ||
        (target != defaultBase &&
            parseDebugServer(target.toString()) != target)) {
      throw const ApiError('Alamat server lokal tidak diizinkan.');
    }
    final gen = generation;
    final req = http.Request('GET', Uri.parse('$target/health'))
      ..followRedirects = false;
    try {
      final result = await _http
          .send(req)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 6));
      if (result.statusCode != 200 ||
          jsonDecode(result.body)['status'] != 'ok') {
        throw const Offline();
      }
    } catch (_) {
      throw const ApiError(
        'API tidak merespons. Periksa alamat, jaringan, dan status server di Mac.',
      );
    }
    if (signedIn || gen != generation) {
      throw const ApiError('Sesi sudah berubah.');
    }
    if (base == target) return;
    // A new address requires a fresh login, including after a cold restart.
    await vault.write(
      'session_${Uri.encodeComponent(target.toString())}',
      null,
    );
    await vault.write(
      _serverKey,
      target == defaultBase ? null : target.toString(),
    );
    _override = target == defaultBase ? null : target;
    _generation++;
  }

  Future<void> restore() async {
    final gen = generation;
    if (kDebugMode) {
      final saved =
          await vault.read(_serverKey).timeout(const Duration(seconds: 8));
      if (gen != generation) return;
      _override = parseDebugServer(saved ?? '');
    }
    // Time out the read itself so a slow response cannot change a later session.
    final raw =
        await vault.read(_sessionKey).timeout(const Duration(seconds: 8));
    if (gen != generation || raw == null) return;
    dynamic data;
    try {
      data = jsonDecode(raw);
    } on FormatException {
      await clear();
      return;
    }
    if (data is! RowData ||
        data['uid'] is! String ||
        data['token'] is! String ||
        data['expires_at'] is! String ||
        DateTime.tryParse(data['expires_at'])?.isAfter(DateTime.now()) !=
            true) {
      await clear();
      return;
    }
    _token = data['token'];
    _uid = data['uid'];
    try {
      final me = await get('/auth/session');
      if (gen == generation && me['user']?['id'] != _uid) await clear();
    } on Offline {
      // Keep the stored session until Go can verify it again. No cached personal data is shown.
    } on ApiError catch (e) {
      if (e.status == 401 && gen == generation && signedIn) await clear();
    }
  }

  Future<void> login(
      {required String email,
      required String password,
      String otp = ""}) async {
    final data = await post('/auth/login', {
      'email': email,
      'password': password,
      if (otp.isNotEmpty) 'otp': otp.trim()
    });
    if (data['requires_otp'] == true) {
      throw const SecondStepRequired();
    }
    final String token = data['access_token'];
    final String uid = data['user']['id'];
    await vault.write(
        _sessionKey,
        jsonEncode(
            {'uid': uid, 'token': token, 'expires_at': data['expires_at']}));
    _token = token;
    _uid = uid;
    _generation++;
    _session.add(true);
  }

  Future<void> clear() async {
    final contacts = signedIn ? 'contacts_$scope' : null;
    _generation++;
    _token = null;
    _uid = null;
    _session.add(false);
    await vault.write(_sessionKey, null);
    if (contacts != null) await vault.write(contacts, null);
  }

  Future<void> logout() async {
    final gen = generation;
    try {
      await post('/auth/logout', {});
    } finally {
      // The original session may already have expired and been replaced.
      if (signedIn && generation == gen) await clear();
    }
  }

  Future<void> changePassword(String current, String password) async {
    final gen = generation;
    await post('/auth/change-password',
        {'current_password': current, 'password': password});
    if (signedIn && generation == gen) await clear();
  }

  Future<RowData> get(String path) async =>
      await request('GET', path) as RowData;
  Future<List<RowData>> rows(String path) async =>
      (await request('GET', path) as List).cast<RowData>();
  Future<RowData> post(String path, RowData body) async =>
      await request('POST', path, body) as RowData;
  Future<dynamic> request(String method, String path, [RowData? body]) async {
    final gen = generation;
    final req = http.Request(method, url(path))
      ..followRedirects = false
      ..headers.addAll(headers);
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.bodyBytes = utf8.encode(jsonEncode(body));
    }
    try {
      final result = await _http
          .send(req)
          .then(http.Response.fromStream)
          .timeout(
              Duration(seconds: path.contains('/history.xlsx?') ? 90 : 15));
      if (gen != generation) throw const ApiError('Sesi sudah berubah.', 401);
      if (result.statusCode == 401 && signedIn && path != '/auth/login') {
        await clear();
      }
      if (result.statusCode < 200 || result.statusCode >= 300) {
        String? msg;
        try {
          msg = jsonDecode(utf8.decode(result.bodyBytes))['error'] as String?;
        } catch (_) {}
        throw ApiError(msg ?? 'Permintaan gagal.', result.statusCode);
      }
      if (Uri.parse(path).path.endsWith('/history.xlsx') &&
          result.headers['content-type']?.split(';').first ==
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' &&
          result.bodyBytes.length <= 32 * 1024 * 1024) {
        return result.bodyBytes;
      }
      if (result.headers['content-type'] == 'video/mp4' &&
          path.endsWith('/recordings') &&
          result.bodyBytes.length <= 12 * 1024 * 1024) {
        return result.bodyBytes;
      }
      if (result.headers['content-type'] == 'image/jpeg' &&
          (path.contains('/service-photos/') ||
              Uri.parse(path).path.endsWith('/proof') ||
              (path.contains('/finance/follow/proof/') &&
                  path.endsWith('/image')) ||
              (path.contains('/cameras/') && path.endsWith('/frame')) ||
              (path.contains('/desk/') &&
                  Uri.parse(path).path.endsWith('/image')))) {
        return result.bodyBytes;
      }
      if (result.headers['content-type'] == 'application/pdf' &&
          (Uri.parse(path).path.endsWith('/receipt') ||
              path.endsWith('/pdf'))) {
        return result.bodyBytes;
      }
      return jsonDecode(utf8.decode(result.bodyBytes));
    } on http.ClientException {
      throw const Offline();
    } on TimeoutException {
      throw const Offline();
    }
  }

  Future<void> dispose() async {
    _http.close();
    await _session.close();
  }
}
