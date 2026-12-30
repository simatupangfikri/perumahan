import 'go_client.dart';
import 'live_sync.dart';
export 'go_client.dart';
export 'live_sync.dart';

class Estate {
  Estate(RowData membership, List<RowData> occupants)
      : id = membership['residential_id'] as String,
        role = membership['role'] as String,
        duty = membership['duty'] as String? ?? '',
        details = membership['residentials'] as RowData? ?? {},
        houses = [
          for (final occupant in occupants)
            if (occupant['residential_id'] == membership['residential_id'] &&
                occupant['houses'] is RowData)
              occupant['houses'] as RowData,
        ];

  final String id;
  final String role;
  final String duty;
  bool get canSeeDues =>
      role == "owner" || duty == "treasurer" || duty == "auditor";
  final RowData details;
  final List<RowData> houses;

  String get name => details['name'] as String? ?? 'Perumahan';
  String get roleLabel => switch (role) {
        'resident' => 'Penghuni',
        'security' => 'Petugas keamanan',
        'owner' => 'Pengelola',
        _ => role,
      };
}

class ResidentAccount {
  ResidentAccount(this.name, this.email, this.phone, this.estates,
      {this.admin = false});
  final bool admin;
  final String name;
  final String email;
  final String phone;
  final List<Estate> estates;
}

class ResidentService {
  ResidentService(this.client, this.sync);
  final GoClient client;
  final LiveSync sync;
  Future<ResidentAccount> account() async {
    final data = await client.get('/me/access');
    final me = data['user'];
    final occupants = (data['occupants'] as List).cast<RowData>();
    return ResidentAccount(
        me['full_name'] ?? me['email'],
        me['email'],
        me['phone'] ?? '',
        [for (final row in data['memberships']) Estate(row, occupants)],
        admin: data['admin'] == true);
  }

  Future<void> updateProfile(String name, String phone) async {
    await client
        .request('PUT', '/me/profile', {'full_name': name, 'phone': phone});
  }

  Future<List<RowData>> reports(String estate) =>
      client.rows('${estatePath(estate)}/reports');
  Future<bool> sendReport(
          {required String id,
          required String estate,
          required String category,
          required String title,
          required String location,
          String? photo,
          required String description}) =>
      sync.outbox.send(estate, 'reports', {
        'id': id,
        'category': category,
        'title': title,
        'location': location,
        if (photo != null) 'photo': photo,
        'description': description
      });
  Future<List<RowData>> cameras(String estate) =>
      client.rows('${estatePath(estate)}/cameras');
}
