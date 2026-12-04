import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';

/// Persisted App Lock configuration stored encrypted inside Android Keystore.
class AppLockConfig {
  final bool enabled;
  final bool biometricEnabled;
  final String? pinHash;
  final String? pinSalt;
  final int iterations;
  final int? pinLength;

  /// `0` = immediately on background, `> 0` = grace delay in seconds, `-1` = cold launch only.
  final int autoLockDelaySeconds;
  final int failedAttempts;
  final int lockoutUntilMs;

  const AppLockConfig({
    this.enabled = false,
    this.biometricEnabled = false,
    this.pinHash,
    this.pinSalt,
    this.iterations = PinHasher.defaultIterations,
    this.pinLength,
    this.autoLockDelaySeconds = 0,
    this.failedAttempts = 0,
    this.lockoutUntilMs = 0,
  });

  bool get hasPin =>
      pinHash != null &&
      pinHash!.isNotEmpty &&
      pinSalt != null &&
      pinSalt!.isNotEmpty;

  AppLockConfig copyWith({
    bool? enabled,
    bool? biometricEnabled,
    String? pinHash,
    String? pinSalt,
    int? iterations,
    int? pinLength,
    bool clearPin = false,
    int? autoLockDelaySeconds,
    int? failedAttempts,
    int? lockoutUntilMs,
  }) {
    return AppLockConfig(
      enabled: enabled ?? this.enabled,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      pinHash: clearPin ? null : (pinHash ?? this.pinHash),
      pinSalt: clearPin ? null : (pinSalt ?? this.pinSalt),
      iterations: iterations ?? this.iterations,
      pinLength: clearPin ? null : (pinLength ?? this.pinLength),
      autoLockDelaySeconds: autoLockDelaySeconds ?? this.autoLockDelaySeconds,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockoutUntilMs: lockoutUntilMs ?? this.lockoutUntilMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'biometricEnabled': biometricEnabled,
        'pinHash': pinHash,
        'pinSalt': pinSalt,
        'iterations': iterations,
        'pinLength': pinLength,
        'autoLockDelaySeconds': autoLockDelaySeconds,
        'failedAttempts': failedAttempts,
        'lockoutUntilMs': lockoutUntilMs,
      };

  factory AppLockConfig.fromJson(Map<String, dynamic> json) {
    return AppLockConfig(
      enabled: json['enabled'] as bool? ?? false,
      biometricEnabled: json['biometricEnabled'] as bool? ?? false,
      pinHash: json['pinHash'] as String?,
      pinSalt: json['pinSalt'] as String?,
      iterations:
          (json['iterations'] as num?)?.toInt() ?? PinHasher.defaultIterations,
      pinLength: (json['pinLength'] as num?)?.toInt(),
      autoLockDelaySeconds:
          (json['autoLockDelaySeconds'] as num?)?.toInt() ?? 0,
      failedAttempts: (json['failedAttempts'] as num?)?.toInt() ?? 0,
      lockoutUntilMs: (json['lockoutUntilMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Cryptographic salted PIN key-stretching helper (iterated HMAC-SHA256).
abstract final class PinHasher {
  static const int defaultIterations = 10000;

  static ({String hash, String salt, int iterations}) hashPin(
    String pin, {
    int iterations = defaultIterations,
  }) {
    final rng = Random.secure();
    final saltBytes = Uint8List.fromList(
      List<int>.generate(16, (_) => rng.nextInt(256)),
    );
    final saltB64 = base64Encode(saltBytes);
    final digestB64 = _derive(pin, saltBytes, iterations);
    return (hash: digestB64, salt: saltB64, iterations: iterations);
  }

  static bool verifyPin(
    String pin, {
    required String? storedHash,
    required String? storedSalt,
    required int iterations,
  }) {
    if (storedHash == null ||
        storedSalt == null ||
        storedHash.isEmpty ||
        storedSalt.isEmpty) {
      return false;
    }
    try {
      final saltBytes = base64Decode(storedSalt);
      final candidate = _derive(pin, saltBytes, iterations);
      return _constantTimeEquals(candidate, storedHash);
    } catch (_) {
      return false;
    }
  }

  static String _derive(String pin, Uint8List salt, int iterations) {
    final pinBytes = utf8.encode(pin);
    final hmac = Hmac(sha256, pinBytes);
    List<int> acc = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
    for (int i = 1; i < iterations; i++) {
      acc = hmac.convert(acc).bytes;
    }
    return base64Encode(acc);
  }

  static bool _constantTimeEquals(String a, String b) {
    final aBytes = utf8.encode(a);
    final bBytes = utf8.encode(b);
    if (aBytes.length != bBytes.length) return false;
    int diff = 0;
    for (int i = 0; i < aBytes.length; i++) {
      diff |= aBytes[i] ^ bBytes[i];
    }
    return diff == 0;
  }
}

/// Persistence contract for App Lock configuration.
abstract interface class AppLockStore {
  Future<AppLockConfig?> readConfig();
  Future<void> writeConfig(AppLockConfig config);
  Future<void> clear();
}

/// Keystore-backed implementation using [FlutterSecureStorage].
class SecureAppLockStore implements AppLockStore {
  static const String _storageKey = 'novafiles_app_lock_config_v1';

  final FlutterSecureStorage _storage;

  const SecureAppLockStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<AppLockConfig?> readConfig() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppLockConfig.fromJson(decoded);
      }
      if (decoded is Map) {
        return AppLockConfig.fromJson(Map<String, dynamic>.from(decoded));
      }
      return null;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeConfig(AppLockConfig config) async {
    await _storage.write(
      key: _storageKey,
      value: jsonEncode(config.toJson()),
    );
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _storageKey);
  }
}

/// Biometric verification contract for hardware / test substitution.
abstract interface class BiometricAuthClient {
  Future<bool> isBiometricAvailable();

  Future<bool> authenticate({
    required String localizedReason,
    String? signInTitle,
    String? cancelButton,
  });
}

/// Production biometric client backed by `local_auth`.
class LocalAuthBiometricClient implements BiometricAuthClient {
  final LocalAuthentication _auth;

  LocalAuthBiometricClient({LocalAuthentication? auth})
      : _auth = auth ?? LocalAuthentication();

  @override
  Future<bool> isBiometricAvailable() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      if (!supported || !canCheck) return false;
      final enrolled = await _auth.getAvailableBiometrics();
      return enrolled.isNotEmpty;
    } on LocalAuthException {
      return false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> authenticate({
    required String localizedReason,
    String? signInTitle,
    String? cancelButton,
  }) async {
    try {
      return await _auth.authenticate(
        localizedReason: localizedReason,
        authMessages: <AuthMessages>[
          AndroidAuthMessages(
            signInTitle: signInTitle,
            cancelButton: cancelButton,
          ),
        ],
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException {
      return false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
