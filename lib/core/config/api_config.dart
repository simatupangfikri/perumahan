import 'package:flutter/foundation.dart';

Uri apiBase() {
  const configured = String.fromEnvironment('API_BASE_URL');
  final host = defaultTargetPlatform == TargetPlatform.android
      ? '10.0.2.2'
      : '127.0.0.1';
  final uri =
      Uri.parse(configured.isEmpty ? 'http://$host:8080/api/v1' : configured);
  if (!uri.hasAuthority ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      (uri.scheme != 'https' && !(kDebugMode && uri.scheme == 'http'))) {
    throw const FormatException(
        'Tetapkan API_BASE_URL HTTPS untuk build distribusi.');
  }
  return uri.replace(path: uri.path.replaceFirst(RegExp(r'/+$'), ''));
}

/// Only explicitly confirmed local demo addresses from Server Manager.
Uri? parseDebugServer(String value) {
  if (!kDebugMode || value.length > 150) return null;
  final match = RegExp(
    r'^(https?)://([a-z0-9.-]+):([1-9][0-9]{3,4})(?:/api/v1)?/?$',
  ).firstMatch(value.trim().toLowerCase());
  if (match == null) return null;
  final host = match[2]!;
  final port = int.parse(match[3]!);
  if (port < 1024 || port > 65535 || port == 8787) return null;
  final parts = host.split('.');
  final local =
      RegExp(r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.local$').hasMatch(host);
  if (!local && host != '127.0.0.1' && host != 'localhost') {
    if (parts.length != 4 ||
        parts.any(
          (v) =>
              !RegExp(r'^(0|[1-9][0-9]{0,2})$').hasMatch(v) ||
              int.parse(v) > 255,
        )) {
      return null;
    }
    final second = int.parse(parts[1]);
    if (!(parts[0] == '10' ||
        (parts[0] == '172' && second >= 16 && second <= 31) ||
        (parts[0] == '192' && second == 168))) {
      return null;
    }
  }
  return Uri(scheme: match[1], host: host, port: port, path: '/api/v1');
}
