import '../../data/go_client.dart';

class InvitationService {
  InvitationService(this.api);
  final GoClient api;
  Future<RowData> createInvitation(
          {required String email, required String role, String? houseId}) =>
      api.post('/invitations', {
        'email': email,
        'role': role,
        if (houseId != null) 'house_id': houseId
      });
  Future<void> acceptInvitation(String token) async {
    final code = RegExp(
            r'(?:^|[?&#](?:invitation|token|invitation_token)=)([0-9a-fA-F]{64})(?:$|[&#])')
        .firstMatch(token.trim())
        ?.group(1);
    if (code == null) throw const ApiError('Kode undangan tidak valid.');
    await api.post('/invitations/accept', {'invitation_token': code});
  }
}
