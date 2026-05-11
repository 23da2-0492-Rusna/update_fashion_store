class UserSession {
  static final UserSession _instance = UserSession._internal();
  factory UserSession() => _instance;
  UserSession._internal();

  String? name;
  String? email;
  String? phone;

  void setBypassUser({String? name, String? email, String? phone}) {
    this.name = name;
    this.email = email;
    this.phone = phone;
  }

  void clearSession() {
    name = null;
    email = null;
    phone = null;
  }
}
