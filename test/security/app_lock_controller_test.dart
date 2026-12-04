import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nova_files/src/features/security/app_lock_controller.dart';
import 'package:nova_files/src/features/security/app_lock_storage.dart';

class InMemoryAppLockStore implements AppLockStore {
  AppLockConfig? stored;

  @override
  Future<void> clear() async {
    stored = null;
  }

  @override
  Future<AppLockConfig?> readConfig() async => stored;

  @override
  Future<void> writeConfig(AppLockConfig config) async {
    stored = config;
  }
}

class MockBiometricClient extends Mock implements BiometricAuthClient {}

void main() {
  late InMemoryAppLockStore store;
  late MockBiometricClient biometrics;
  late DateTime fakeNow;

  setUp(() {
    store = InMemoryAppLockStore();
    biometrics = MockBiometricClient();
    fakeNow = DateTime(2026, 11, 30, 12, 0, 0);

    when(() => biometrics.isBiometricAvailable()).thenAnswer((_) async => true);
    when(
      () => biometrics.authenticate(
        localizedReason: any(named: 'localizedReason'),
        signInTitle: any(named: 'signInTitle'),
        cancelButton: any(named: 'cancelButton'),
      ),
    ).thenAnswer((_) async => true);
  });

  test('PinHasher uses random salts and constant-time digest verification', () {
    final h1 = PinHasher.hashPin('2580', iterations: 200);
    final h2 = PinHasher.hashPin('2580', iterations: 200);

    expect(h1.salt, isNot(equals(h2.salt)));
    expect(h1.hash, isNot(equals(h2.hash)));
    expect(
      PinHasher.verifyPin(
        '2580',
        storedHash: h1.hash,
        storedSalt: h1.salt,
        iterations: h1.iterations,
      ),
      isTrue,
    );
    expect(
      PinHasher.verifyPin(
        '0852',
        storedHash: h1.hash,
        storedSalt: h1.salt,
        iterations: h1.iterations,
      ),
      isFalse,
    );
  });

  test('AppLockController persists PIN + biometric settings and locks on cold init', () async {
    final controller = AppLockController(
      store: store,
      biometrics: biometrics,
      now: () => fakeNow,
    );
    await controller.initialize();
    expect(controller.isEnabled, isFalse);
    expect(controller.isLocked, isFalse);

    await controller.enableWithPin('1234', enableBiometric: true);
    expect(controller.isEnabled, isTrue);
    expect(controller.isBiometricEnabled, isTrue);
    expect(controller.isLocked, isFalse);
    expect(controller.storedPinLength, 4);
    expect(store.stored?.pinHash, isNotNull);
    expect(store.stored?.pinHash, isNot(contains('1234')));
    controller.dispose();

    // Recreate controller as fresh cold launch -> must start locked!
    final coldStart = AppLockController(
      store: store,
      biometrics: biometrics,
      now: () => fakeNow,
    );
    await coldStart.initialize();
    expect(coldStart.isEnabled, isTrue);
    expect(coldStart.isLocked, isTrue);

    expect(await coldStart.unlockWithPin('9999'), isFalse);
    expect(coldStart.isLocked, isTrue);
    expect(await coldStart.unlockWithPin('1234'), isTrue);
    expect(coldStart.isLocked, isFalse);
    coldStart.dispose();
  });

  test('AppLockController enforces cooldown after 5 wrong PIN attempts', () async {
    final controller = AppLockController(
      store: store,
      biometrics: biometrics,
      now: () => fakeNow,
    );
    await controller.initialize();
    await controller.enableWithPin('5678');
    controller.lockNow();
    expect(controller.isLocked, isTrue);

    for (int i = 0; i < AppLockController.maxAttemptsBeforeCooldown; i++) {
      expect(await controller.unlockWithPin('0000'), isFalse);
    }

    expect(controller.isLockedOut, isTrue);
    expect(
      controller.lockoutRemainingSeconds,
      AppLockController.cooldownSeconds,
    );

    // Correct PIN must stay rejected while locked out.
    expect(await controller.unlockWithPin('5678'), isFalse);
    expect(controller.isLocked, isTrue);

    // Advance past cooldown -> unlocks cleanly.
    fakeNow = fakeNow.add(const Duration(seconds: 31));
    expect(controller.isLockedOut, isFalse);
    expect(await controller.unlockWithPin('5678'), isTrue);
    expect(controller.isLocked, isFalse);
    controller.dispose();
  });

  test('AppLockController respects auto-lock timing and suppresses USB/SAF prompt relocks', () async {
    final controller = AppLockController(
      store: store,
      biometrics: biometrics,
      now: () => fakeNow,
    );
    await controller.initialize();
    await controller.enableWithPin('4321');

    // Default immediate (0s): backgrounding & resuming locks immediately.
    controller.onLifecycleChanged(AppLifecycleState.paused);
    controller.onLifecycleChanged(AppLifecycleState.resumed);
    expect(controller.isLocked, isTrue);
    await controller.unlockWithPin('4321');

    // System permission prompt suppression prevents false relock.
    controller.suppressNextResumeLock();
    controller.onLifecycleChanged(AppLifecycleState.paused);
    fakeNow = fakeNow.add(const Duration(seconds: 2));
    controller.onLifecycleChanged(AppLifecycleState.resumed);
    expect(controller.isLocked, isFalse);

    // 30-second grace delay: stays unlocked before 30s, locks after >= 30s.
    await controller.setAutoLockDelay(30);
    controller.onLifecycleChanged(AppLifecycleState.paused);
    fakeNow = fakeNow.add(const Duration(seconds: 15));
    controller.onLifecycleChanged(AppLifecycleState.resumed);
    expect(controller.isLocked, isFalse);

    controller.onLifecycleChanged(AppLifecycleState.paused);
    fakeNow = fakeNow.add(const Duration(seconds: 31));
    controller.onLifecycleChanged(AppLifecycleState.resumed);
    expect(controller.isLocked, isTrue);
    await controller.unlockWithPin('4321');

    // Launch-only (-1): never locks on background resume.
    await controller.setAutoLockDelay(-1);
    controller.onLifecycleChanged(AppLifecycleState.paused);
    fakeNow = fakeNow.add(const Duration(minutes: 10));
    controller.onLifecycleChanged(AppLifecycleState.resumed);
    expect(controller.isLocked, isFalse);

    controller.dispose();
  });

  test('unlockWithBiometrics unlocks app cleanly and clears failed attempts', () async {
    final controller = AppLockController(
      store: store,
      biometrics: biometrics,
      now: () => fakeNow,
    );
    await controller.initialize();
    await controller.enableWithPin('2468', enableBiometric: true);
    controller.lockNow();
    await controller.unlockWithPin('1111');
    expect(controller.failedAttempts, 1);

    final ok = await controller.unlockWithBiometrics(reason: 'Unlock');
    expect(ok, isTrue);
    expect(controller.isLocked, isFalse);
    expect(controller.failedAttempts, 0);
    controller.dispose();
  });
}
