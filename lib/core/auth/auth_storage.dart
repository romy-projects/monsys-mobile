import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final authStorageProvider = Provider<AuthStorage>((ref) {
  return AuthStorage();
});

class AuthStorage {
  AuthStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  static const _tokenKey = 'auth_token';
  static const _userKey = 'auth_user';
  static const _rememberMeKey = 'remember_me';

  String? _memoryToken;
  String? _memoryUser;
  bool _rememberMe = true;

  bool get rememberMe => _rememberMe;

  /// Null means this installation predates the explicit persistence choice.
  Future<bool?> getRememberMePreference() async {
    final stored = await _storage.read(key: _rememberMeKey);
    if (stored == 'true') return true;
    if (stored == 'false') return false;
    return null;
  }

  /// Loads the persistence policy before router startup.
  ///
  /// Existing installations with a stored token retain their current behavior
  /// once; new installations default to no persisted session.
  Future<void> initializeRememberMe() async {
    final preference = await getRememberMePreference();
    final persistedToken = await _storage.read(key: _tokenKey);
    final persistedUser = await _storage.read(key: _userKey);

    if (persistedToken != null) _memoryToken = persistedToken;
    if (persistedUser != null) _memoryUser = persistedUser;

    if (preference == null) {
      _rememberMe = persistedToken != null;
      await _storage.write(
        key: _rememberMeKey,
        value: _rememberMe ? 'true' : 'false',
      );
      return;
    }

    _rememberMe = preference;
    if (!_rememberMe) {
      _memoryToken = null;
      _memoryUser = null;
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _userKey);
    }
  }

  Future<void> setRememberMe(bool value) async {
    _rememberMe = value;
    await _storage.write(key: _rememberMeKey, value: value ? 'true' : 'false');
    if (value) {
      await persistMemorySession();
    } else {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _userKey);
    }
  }

  Future<void> saveToken(String token) async {
    _memoryToken = token;
    if (_rememberMe) {
      await _storage.write(key: _tokenKey, value: token);
    }
  }

  Future<String?> getToken() async {
    return _memoryToken ?? await _storage.read(key: _tokenKey);
  }

  Future<void> deleteToken() async {
    _memoryToken = null;
    await _storage.delete(key: _tokenKey);
  }

  Future<void> saveUser(String userJson) async {
    _memoryUser = userJson;
    if (_rememberMe) {
      await _storage.write(key: _userKey, value: userJson);
    }
  }

  Future<String?> getUser() async {
    return _memoryUser ?? await _storage.read(key: _userKey);
  }

  Future<void> persistMemorySession() async {
    if (_memoryToken != null) {
      await _storage.write(key: _tokenKey, value: _memoryToken!);
    }
    if (_memoryUser != null) {
      await _storage.write(key: _userKey, value: _memoryUser!);
    }
  }

  /// Convenience accessor for the authenticated user's role
  /// (owner_pusat / regional_leader / owner_cabang / staff_gudang).
  Future<String?> getRole() async {
    final userJson = await getUser();
    if (userJson == null) return null;
    try {
      final user = jsonDecode(userJson);
      if (user is Map<String, dynamic>) {
        return user['role'] as String?;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearAll() async {
    _memoryToken = null;
    _memoryUser = null;
    _rememberMe = false;
    await _storage.deleteAll();
  }
}
