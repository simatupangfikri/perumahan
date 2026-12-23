import '../data/go_client.dart';

String appError(Object error) {
  if (error is ApiError) return error.message;
  if (error is Offline) {
    return 'Koneksi ke server terputus. Periksa jaringan dan coba lagi.';
  }
  return 'Permintaan gagal. Periksa koneksi Anda dan coba lagi.';
}
