import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorage {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const _kAccessToken = 'accessToken';
  static const _kRefreshToken = 'refreshToken';
  static const _kUser = 'user';
  static const _kFcmToken = 'fcmToken';

  static Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) =>
      Future.wait([
        _storage.write(key: _kAccessToken, value: accessToken),
        _storage.write(key: _kRefreshToken, value: refreshToken),
      ]).then((_) {});

  static Future<String?> getAccessToken() =>
      _storage.read(key: _kAccessToken);

  static Future<String?> getRefreshToken() =>
      _storage.read(key: _kRefreshToken);

  static Future<void> saveUser(String userJson) =>
      _storage.write(key: _kUser, value: userJson);

  static Future<String?> getUser() => _storage.read(key: _kUser);

  static Future<void> saveFcmToken(String token) =>
      _storage.write(key: _kFcmToken, value: token);

  static Future<String?> getFcmToken() => _storage.read(key: _kFcmToken);

  static Future<void> clearAll() => _storage.deleteAll();
}
