import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Hardware-backed [LocalStorage] adapter storing Supabase auth session tokens
/// inside Android EncryptedSharedPreferences / Keystore instead of plaintext
/// `SharedPreferences`.
///
/// Hardened with `resetOnError: true`, serialized read/write/delete operations,
/// and defensive `try/catch` so Android Keystore corruption during rapid
/// sign-out / sign-in never permanently bricks app startup.
class SecureSupabaseLocalStorage extends LocalStorage {
  SecureSupabaseLocalStorage({
    FlutterSecureStorage? storage,
  }) : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(
                encryptedSharedPreferences: true,
                resetOnError: true,
              ),
            );

  final FlutterSecureStorage _storage;

  static const String _sessionKey = 'supabase.auth.token';

  // Serializes Keystore access to avoid concurrent write/delete corruption.
  Future<void> _opChain = Future<void>.value();

  Future<T> _serialized<T>(Future<T> Function() action) {
    final next = _opChain.then((_) => action());
    _opChain = next.then((_) {}, onError: (_) {});
    return next;
  }

  Future<void> _safeDelete() async {
    try {
      await _storage.delete(key: _sessionKey);
    } catch (e) {
      debugPrint('SecureSupabaseLocalStorage delete recovery failed: $e');
      try {
        await _storage.deleteAll();
      } catch (_) {}
    }
  }

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> accessToken() => _serialized(() async {
    try {
      return await _storage.read(key: _sessionKey);
    } catch (e) {
      debugPrint('SecureSupabaseLocalStorage read error (resetting): $e');
      await _safeDelete();
      return null;
    }
  });

  @override
  Future<bool> hasAccessToken() => _serialized(() async {
    try {
      return await _storage.containsKey(key: _sessionKey);
    } catch (e) {
      debugPrint('SecureSupabaseLocalStorage containsKey error (resetting): $e');
      await _safeDelete();
      return false;
    }
  });

  @override
  Future<void> persistSession(String persistSessionString) => _serialized(() async {
    try {
      await _storage.write(key: _sessionKey, value: persistSessionString);
    } catch (e) {
      debugPrint('SecureSupabaseLocalStorage write error (retrying after reset): $e');
      await _safeDelete();
      try {
        await _storage.write(key: _sessionKey, value: persistSessionString);
      } catch (_) {}
    }
  });

  @override
  Future<void> removePersistedSession() => _serialized(_safeDelete);
}
