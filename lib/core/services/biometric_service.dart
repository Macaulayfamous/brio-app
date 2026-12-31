import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import '../localization/app_locale.dart';

/// Fingerprint / face check (UAT V3-005, option B). Opt-in only; the email
/// code always remains available.
class BiometricService {
  BiometricService._();

  static final LocalAuthentication _auth = LocalAuthentication();

  /// True when this device can do a biometric check right now.
  static Future<bool> isAvailable() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      if (!await _auth.canCheckBiometrics) return false;
      return (await _auth.getAvailableBiometrics()).isNotEmpty;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Shows the system fingerprint / face prompt. False when cancelled,
  /// failed or unavailable (the caller falls back to the email code).
  static Future<bool> authenticate() async {
    try {
      return await _auth.authenticate(
        localizedReason: tr(
          'Confirm it is you to sign in to BRIMX',
          'Confirma que eres tú para entrar a BRIMX',
        ),
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
