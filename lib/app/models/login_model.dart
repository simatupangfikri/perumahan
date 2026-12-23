class LoginModel {
  String? userEmail;
  String? userRole;
  String? userName;
  String? namaUser;
  int? iat;

  LoginModel({
    this.userEmail,
    this.userRole,
    this.userName,
    this.namaUser,
    this.iat,
  });

  LoginModel.fromJson(Map<String, dynamic> json) {
    userEmail = json['userEmail'];
    userRole = json['userRole'];
    userName = json['userName'];
    namaUser = json['namaUser'];
    iat = json['iat'];
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['userEmail'] = userEmail;
    data['userRole'] = userRole;
    data['userName'] = userName;
    data['nameUser'] = namaUser;
    data['iat'] = iat;
    return data;
  }
}
