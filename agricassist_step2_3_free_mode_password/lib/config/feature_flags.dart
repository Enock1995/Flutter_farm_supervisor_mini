// lib/config/feature_flags.dart
// Developed by Sir Enocks — Cor Technologies
//
// Non-secret build flags (safe to commit).

class FeatureFlags {
  /// true  = every user gets every available feature for free: no trial,
  ///         no paywall, no lockouts, no subscription UI.
  /// false = original trial / subscription behaviour (code is kept intact).
  static const bool freeMode = true;
}
