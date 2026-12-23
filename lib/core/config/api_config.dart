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
