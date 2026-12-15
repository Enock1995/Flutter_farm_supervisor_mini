// lib/config/feature_flags.dart
// Developed by Sir Enocks — Cor Technologies
//
// Non-secret build flags (safe to commit).

class FeatureFlags {
  /// true  = every user gets every available feature for free: no trial,
  ///         no paywall, no lockouts, no subscription UI.
  /// false = original trial / subscription behaviour (code is kept intact).
  static const bool freeMode = true;

  /// Hidden for the first Play Store release. All code, routes and database
  /// tables are kept; set a flag to true to bring the module back.
  static const bool showVetServices = false;
  static const bool showMudhumeniNetwork = false;
  static const bool showMarketPrices = false;
}
