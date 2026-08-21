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
    final Map<String, dynamic> data = Map<String, dynamic>();
    data['userEmail'] = this.userEmail;
    data['userRole'] = this.userRole;
    data['userName'] = this.userName;
    data['nameUser'] = this.namaUser;
    data['iat'] = this.iat;
    return data;
  }
}
