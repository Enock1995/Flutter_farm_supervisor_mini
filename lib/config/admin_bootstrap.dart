// lib/config/admin_bootstrap.dart
// Developed by Sir Enocks — Cor Technologies
//
// One-time bootstrap of the single top-level (national_admin) account.
// No phone number or password lives in the source code. To bootstrap, build
// YOUR OWN copy with:
//
//   flutter run --release --dart-define=ADMIN_BOOTSTRAP_PHONE=0771234567
//
// then register or log in with that number. If no national admin exists yet
// on the device, that account becomes the national admin. The role is stored
// in the local database, so it persists after you install a normal build.
// A Play Store build is built WITHOUT the define: nobody can self-promote.

class AdminBootstrap {
  static const String _raw =
      String.fromEnvironment('ADMIN_BOOTSTRAP_PHONE', defaultValue: '');

  /// Same normalisation the app uses for stored phone numbers (263...).
  static String _normalize(String phone) {
    phone = phone.trim().replaceAll(' ', '').replaceAll('-', '');
    if (phone.startsWith('+')) phone = phone.substring(1);
    if (phone.startsWith('0')) phone = '263${phone.substring(1)}';
    if (!phone.startsWith('263')) phone = '263$phone';
    return phone;
  }

  static bool get isConfigured => _raw.trim().isNotEmpty;

  static bool matches(String storedPhone) =>
      isConfigured && _normalize(storedPhone) == _normalize(_raw);
}
