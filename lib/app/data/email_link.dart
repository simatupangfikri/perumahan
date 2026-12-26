import 'go_client.dart';

// Resolve the code only. The destination API remains the one selected by the user.
String emailCode(String raw, Uri server, {required bool reset}) {
  final text = raw.trim();
  final exact = RegExp(r'^[0-9a-fA-F]{64}$');
  if (exact.hasMatch(text)) return text;
  final link = Uri.tryParse(text);
  if (link == null ||
      !link.hasAuthority ||
      !const ['http', 'https'].contains(link.scheme) ||
      link.userInfo.isNotEmpty ||
      link.origin != server.origin) {
    throw const ApiError(
        'Periksa alamat server. Jika alamat lokal berbeda, tempel hanya kode dari email.');
  }
  final expected = reset ? '/atur-password' : '/verifikasi';
  final canonical = link.scheme == 'https' && link.path == '$expected/';
  if (link.hasQuery || (!canonical && link.path != '/')) {
    throw const ApiError('Alamat tautan tidak sesuai.');
  }
  final route =
      Uri.tryParse(canonical ? '$expected?${link.fragment}' : link.fragment);
  final code = route?.queryParametersAll['code'] ?? const <String>[];
  if (route == null ||
      route.hasAuthority ||
      route.hasScheme ||
      route.hasFragment ||
      (canonical && route.queryParametersAll.length != 1) ||
      route.path != expected ||
      code.length != 1 ||
      !exact.hasMatch(code.first)) {
    throw const ApiError('Tautan tidak sesuai dengan tindakan yang dipilih.');
  }
  return code.first;
}
