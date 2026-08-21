import 'package:shared_preferences/shared_preferences.dart';

class LocalStorage {
  // * KEYS FOR STORING SESSION VALUE
  static const String isOnboard = 'IS_ONBOARD';
  static const String language = 'LANGUAGE';
  static const String isPermissionGranted = 'IS_PERMISSION_GRANTED';
  static const String isGuest = 'IS_GUEST';
  static const String isLoggedIn = 'IS_LOGGED_IN';
  static const String bearerToken = 'BEARER_TOKEN';
  static const String dataProfile = 'DATA_PROFILE';
  static const String userRoleKey = 'USER_ROLE';
  static const String userNameKey = 'USER_NAME';

  // * METHODS FOR MODIFY AND GET SESSION VALUE
  // static Future<bool> checkIsOnboard() async {
  //   final preferences = await SharedPreferences.getInstance();
  //   return preferences.getBool(isOnboard) ?? false;
  // }

  // static Future<bool> setIsOnboard() async {
  //   final preferences = await SharedPreferences.getInstance();
  //   return await preferences.setBool(isOnboard, true);
  // }

  // static Future<bool> checkIsPermissionGranted() async {
  //   final preferences = await SharedPreferences.getInstance();
  //   return preferences.getBool(isPermissionGranted) ?? false;
  // }

  // static Future<bool> setIsPermissionGranted() async {
  //   final preferences = await SharedPreferences.getInstance();
  //   return await preferences.setBool(isPermissionGranted, true);
  // }

  // static Future<bool> checkIsGuest() async {
  //   final preferences = await SharedPreferences.getInstance();
  //   return preferences.getBool(isGuest) ?? false;
  // }

  // static Future<bool> setIsGuest() async {
  //   final preferences = await SharedPreferences.getInstance();
  //   return await preferences.setBool(isGuest, true);
  // }

  // static Future<Locale> getActiveLanguage() async {
  //   final preferences = await SharedPreferences.getInstance();
  //   final locale = preferences.getString(language) ?? "ID";

  //   switch (locale) {
  //     case "ID":
  //       return const Locale("id", "ID");
  //     case "EN":
  //       return const Locale("en", "US");
  //     default:
  //       return const Locale("id", "ID");
  //   }
  // }

  // static Future<bool> setActiveLanguage(Language selectedLanguage) async {
  //   final preferences = await SharedPreferences.getInstance();

  //   switch (selectedLanguage) {
  //     case Language.indonesian:
  //       return await preferences.setString(language, "ID");
  //     case Language.english:
  //       return await preferences.setString(language, "EN");
  //     default:
  //       return await preferences.setString(language, "ID");
  //   }
  // }

  static Future<bool> checkIsLoggedIn() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(isLoggedIn) ?? false;
  }

  static Future<bool> saveToken(String token) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(isLoggedIn, true);
    return await preferences.setString(bearerToken, token);
  }

  static Future<void> saveUserRole(String userRole) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(userRoleKey, userRole);
  }

  static Future<void> saveUserName(String userName) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(userNameKey, userName);
  }

  // static Future<String> getBearerToken() async {
  //   final preferences = await SharedPreferences.getInstance();
  //   return preferences.getString(bearerToken) ?? "";
  // }

  static Future<String> getBearerToken() async {
    final preferences = await SharedPreferences.getInstance();
    String? token = preferences.getString(bearerToken);
    if (token == null) {
      throw Exception("Token not found");
    }
    return token;
  }

  static Future<String> getToken() async {
    return await LocalStorage.getBearerToken();
  }

  static Future<String?> getUserRole() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(userRoleKey);
  }

  static Future<String?> getUserName() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(userNameKey);
  }

  // static Future<void> saveDataProfile(DataProfile data) async {
  //   final preferences = await SharedPreferences.getInstance();
  //   String saveProfile = jsonEncode(data);
  //   await preferences.setString(dataProfile, saveProfile);
  // }

  // static Future<DataProfile?> getDataProfile() async {
  //   final preferences = await SharedPreferences.getInstance();
  //   String? profileString = preferences.getString(dataProfile);

  //   if (profileString!.isNotEmpty) {
  //     Map<String, dynamic> profileMap = jsonDecode(profileString);
  //     return DataProfile.fromJson(profileMap);
  //   }
  //   return null;
  // }

  static Future<bool> clearSession() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(dataProfile);
    await preferences.remove(isLoggedIn);
    await preferences.remove(isGuest);
    await preferences.remove(userRoleKey);
    await preferences.remove(userNameKey);
    return await preferences.remove(bearerToken);
  }

  static Future<void> clearUserData() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(dataProfile);
    await preferences.remove(isLoggedIn);
    await preferences.remove(isGuest);
    await preferences.remove(userRoleKey);
    await preferences.remove(userNameKey);
  }

  static Future<bool> hasUserData() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(userRoleKey) && prefs.containsKey(userNameKey);
  }
}
