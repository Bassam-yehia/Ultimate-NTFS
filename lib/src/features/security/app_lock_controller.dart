import 'dart:async';

import 'package:flutter/widgets.dart';

import 'app_lock_storage.dart';

/// Coordinates Fingerprint + backup PIN app lock, brute-force backoff,
/// and Android lifecycle re-locking with safe suppression for USB/SAF system prompts.
class AppLockController extends ChangeNotifier {
  static const int maxAttemptsBeforeCooldown = 5;
  static const int cooldownSeconds = 30;

  final AppLockStore _store;
  final BiometricAuthClient _biometrics;
  final DateTime Function() _now;

  AppLockConfig _config = const AppLockConfig();
  bool _isInitialized = false;
  bool _isLocked = false;
  bool _biometricAvailable = false;
  bool _isAuthenticating = false;
  bool _isAppInactive = false;
  bool _suppressNextResume = false;
  DateTime? _backgroundedAt;
  Timer? _cooldownTimer;

  AppLockController({
    AppLockStore? store,
    BiometricAuthClient? biometrics,
    DateTime Function()? now,
  })  : _store = store ?? const SecureAppLockStore(),
        _biometrics = biometrics ?? LocalAuthBiometricClient(),
        _now = now ?? DateTime.now;

  bool get isInitialized => _isInitialized;
  bool get isEnabled => _config.enabled && _config.hasPin;
  bool get isBiometricEnabled => isEnabled && _config.biometricEnabled;
  bool get isLocked => isEnabled && _isLocked;
  bool get biometricAvailable => _biometricAvailable;
  int get autoLockDelaySeconds => _config.autoLockDelaySeconds;
  int get failedAttempts => _config.failedAttempts;
  int? get storedPinLength => _config.pinLength;
  bool get isAuthenticating => _isAuthenticating;

  /// True while app transitions to Android Recents / inactive while locked or lock-enabled.
  bool get isPrivacyShieldActive =>
      isEnabled && (_isLocked || _isAppInactive) && !_suppressNextResume && !_isAuthenticating;

  int get lockoutRemainingSeconds {
    if (_config.lockoutUntilMs <= 0) return 0;
    final remainingMs =
        _config.lockoutUntilMs - _now().millisecondsSinceEpoch;
    if (remainingMs <= 0) return 0;
    return (remainingMs / 1000).ceil();
  }

  bool get isLockedOut => lockoutRemainingSeconds > 0;

  Future<void> initialize() async {
    final loaded = await _store.readConfig();
    if (loaded != null) {
      _config = loaded;
    }
    _biometricAvailable = await _biometrics.isBiometricAvailable();
    _isLocked = isEnabled;
    _isInitialized = true;
    _syncCooldownTimer();
    notifyListeners();
  }

  Future<void> refreshBiometricAvailability() async {
    final available = await _biometrics.isBiometricAvailable();
    if (available != _biometricAvailable) {
      _biometricAvailable = available;
      notifyListeners();
    }
  }

  /// Marks an outgoing system dialog (USB OTG permission, SAF folder picker,
  /// All-Files settings, Open With, Share sheet) so returning does not relock.
  void suppressNextResumeLock() {
    _suppressNextResume = true;
  }

  void onLifecycleChanged(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
        if (!_isAppInactive) {
          _isAppInactive = true;
          notifyListeners();
        }
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        if (!_suppressNextResume && !_isAuthenticating && _backgroundedAt == null) {
          _backgroundedAt = _now();
        }
        if (!_isAppInactive) {
          _isAppInactive = true;
          notifyListeners();
        }
      case AppLifecycleState.resumed:
        _isAppInactive = false;
        final wasSuppressed = _suppressNextResume;
        _suppressNextResume = false;
        if (!wasSuppressed &&
            !_isAuthenticating &&
            isEnabled &&
            !_isLocked &&
            _shouldLockAfterResume()) {
          _isLocked = true;
        }
        _backgroundedAt = null;
        _syncCooldownTimer();
        notifyListeners();
      case AppLifecycleState.detached:
        break;
    }
  }

  bool _shouldLockAfterResume() {
    final delay = _config.autoLockDelaySeconds;
    if (delay < 0) return false; // Cold launch only
    if (delay == 0) return true; // Immediately
    final pausedAt = _backgroundedAt;
    if (pausedAt == null) return false;
    return _now().difference(pausedAt).inSeconds >= delay;
  }

  /// Enables App Lock with a new 4-8 digit backup PIN (and optional fingerprint).
  Future<void> enableWithPin(
    String pin, {
    bool enableBiometric = false,
  }) async {
    final hashed = PinHasher.hashPin(pin);
    final bioAvailable = await _biometrics.isBiometricAvailable();
    _biometricAvailable = bioAvailable;
    _config = _config.copyWith(
      enabled: true,
      biometricEnabled: enableBiometric && bioAvailable,
      pinHash: hashed.hash,
      pinSalt: hashed.salt,
      iterations: hashed.iterations,
      pinLength: pin.length,
      failedAttempts: 0,
      lockoutUntilMs: 0,
    );
    _isLocked = false;
    await _store.writeConfig(_config);
    _syncCooldownTimer();
    notifyListeners();
  }

  Future<void> updatePin(String newPin) async {
    final hashed = PinHasher.hashPin(newPin);
    _config = _config.copyWith(
      enabled: true,
      pinHash: hashed.hash,
      pinSalt: hashed.salt,
      iterations: hashed.iterations,
      pinLength: newPin.length,
      failedAttempts: 0,
      lockoutUntilMs: 0,
    );
    await _store.writeConfig(_config);
    _syncCooldownTimer();
    notifyListeners();
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    _config = _config.copyWith(biometricEnabled: enabled);
    await _store.writeConfig(_config);
    notifyListeners();
  }

  Future<void> setAutoLockDelay(int seconds) async {
    _config = _config.copyWith(autoLockDelaySeconds: seconds);
    await _store.writeConfig(_config);
    notifyListeners();
  }

  Future<void> disableLock() async {
    _cooldownTimer?.cancel();
    _cooldownTimer = null;
    _config = const AppLockConfig();
    _isLocked = false;
    await _store.clear();
    notifyListeners();
  }

  /// Verifies PIN and unlocks the app when valid. Tracks brute-force cooldown.
  Future<bool> unlockWithPin(String pin) async {
    final matched = await _checkPinWithThrottle(pin);
    if (matched) {
      _isLocked = false;
      notifyListeners();
    }
    return matched;
  }

  /// Verifies PIN for sensitive settings changes without toggling lock state.
  Future<bool> verifyCurrentPin(String pin) => _checkPinWithThrottle(pin);

  Future<bool> _checkPinWithThrottle(String pin) async {
    if (isLockedOut) {
      _syncCooldownTimer();
      notifyListeners();
      return false;
    }

    final valid = PinHasher.verifyPin(
      pin,
      storedHash: _config.pinHash,
      storedSalt: _config.pinSalt,
      iterations: _config.iterations,
    );
    if (valid) {
      _config = _config.copyWith(failedAttempts: 0, lockoutUntilMs: 0);
      _cooldownTimer?.cancel();
      await _store.writeConfig(_config);
      notifyListeners();
      return true;
    }

    final nextFailures = _config.failedAttempts + 1;
    final hitLimit = nextFailures >= maxAttemptsBeforeCooldown;
    final lockoutUntil = hitLimit
        ? _now().add(const Duration(seconds: cooldownSeconds)).millisecondsSinceEpoch
        : 0;
    _config = _config.copyWith(
      failedAttempts: hitLimit ? 0 : nextFailures,
      lockoutUntilMs: lockoutUntil,
    );
    await _store.writeConfig(_config);
    _syncCooldownTimer();
    notifyListeners();
    return false;
  }

  Future<bool> unlockWithBiometrics({
    required String reason,
    String? signInTitle,
    String? cancelButton,
  }) async {
    final ok = await verifyBiometricsForAction(
      reason: reason,
      signInTitle: signInTitle,
      cancelButton: cancelButton,
    );
    if (ok) {
      _isLocked = false;
      _config = _config.copyWith(failedAttempts: 0, lockoutUntilMs: 0);
      _cooldownTimer?.cancel();
      await _store.writeConfig(_config);
      notifyListeners();
    }
    return ok;
  }

  Future<bool> verifyBiometricsForAction({
    required String reason,
    String? signInTitle,
    String? cancelButton,
  }) async {
    if (_isAuthenticating) return false;
    _isAuthenticating = true;
    notifyListeners();
    try {
      return await _biometrics.authenticate(
        localizedReason: reason,
        signInTitle: signInTitle,
        cancelButton: cancelButton,
      );
    } finally {
      _isAuthenticating = false;
      notifyListeners();
    }
  }

  void lockNow() {
    if (!isEnabled) return;
    _isLocked = true;
    notifyListeners();
  }

  void _syncCooldownTimer() {
    _cooldownTimer?.cancel();
    if (!isLockedOut) return;
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!isLockedOut) {
        timer.cancel();
      }
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }
}
