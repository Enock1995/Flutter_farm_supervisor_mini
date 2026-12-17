// lib/services/auth_service.dart
import 'dart:convert';
import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show compute;
import '../constants/app_theme.dart';
import '../config/terms_config.dart';
import '../constants/zimbabwe_districts.dart';
import '../models/user_model.dart';
import 'database_service.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final _storage = const FlutterSecureStorage();
  final _db = DatabaseService();

  UserModel? _currentUser;
  UserModel? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;

  // ---------------------------------------------------------------------------
  // REGISTER
  // ---------------------------------------------------------------------------
  Future<RegistrationResult> register({
    required String fullName,
    required String phone,
    required String password,
    required String district,
    required String province,
    String? email,
    String language = 'en',
    String? securityQuestion,
    String? securityAnswer,
  }) async {
    try {
      final normalizedPhone = _normalizePhone(phone);

      // Check phone not already used
      final phoneExists = await _db.isPhoneRegistered(normalizedPhone);
      if (phoneExists) {
        return RegistrationResult.failure(
            'This phone number is already registered.');
      }

      // Determine agro-ecological region
      final regionResult = await _resolveRegion(district, province);
      if (!regionResult.isResolved) {
        return RegistrationResult.unknownDistrict(district);
      }

      final agroRegion = regionResult.region!;

      // Generate User_ID
      final districtCode = ZimbabweDistricts.getDistrictCode(district);
      final userNumber = await _db.getNextUserNumber(districtCode);
      final userId = _generateUserId(districtCode, userNumber);

      // Hash password
      final passwordHash = await _newHash(password);

      // Hash security answer (lowercase, trimmed — not case-sensitive)
      final securityAnswerHash = securityAnswer != null
          ? await _newHash(_normalizeAnswer(securityAnswer))
          : null;

      // Build user
      final now = DateTime.now();
      final trialEnd = now.add(const Duration(days: AppConstants.trialDays));

      final newUser = UserModel(
        id: _generateInternalId(),
        userId: userId,
        fullName: fullName.trim(),
        phone: normalizedPhone,
        email: email?.trim(),
        district: district.trim(),
        province: province.trim(),
        agroRegion: agroRegion,
        language: language,
        registeredAt: now,
        trialEndsAt: trialEnd,
        isSubscribed: false,
        securityQuestion: securityQuestion,
        securityAnswerHash: securityAnswerHash,
      );

      // Save to SQLite
      await _db.insertUser(newUser);

      // Save password hash + security fields
      final db = await _db.database;
      await db.update(
        'users',
        {
          'password_hash': passwordHash,
          'security_question': securityQuestion,
          'security_answer_hash': securityAnswerHash,
          // The registration screen only allows sign-up after the user ticks
          // "I agree to the Terms and Privacy Policy".
          'terms_version': TermsConfig.version,
          'terms_accepted_at': now.toIso8601String(),
        },
        where: 'user_id = ?',
        whereArgs: [newUser.userId],
      );

      // Cache session
      _currentUser = newUser;
      await _saveSession(newUser.userId);

      return RegistrationResult.success(newUser);
    } catch (e) {
      return RegistrationResult.failure(
          'Registration failed: ${e.toString()}');
    }
  }

  // ---------------------------------------------------------------------------
  // LOGIN
  // ---------------------------------------------------------------------------
  Future<LoginResult> login({
    required String phone,
    required String password,
  }) async {
    try {
      final normalizedPhone = _normalizePhone(phone);

      final user = await _db.getUserByPhone(normalizedPhone);
      if (user == null) {
        return LoginResult.failure(
            'Phone number not registered. Please create an account first.');
      }

      final db = await _db.database;
      final result = await db.query(
        'users',
        columns: ['password_hash'],
        where: 'phone = ?',
        whereArgs: [normalizedPhone],
        limit: 1,
      );
      final stored =
          result.isEmpty ? null : result.first['password_hash'] as String?;

      if (!await _verify(password, stored)) {
        return LoginResult.failure('Incorrect password. Please try again.');
      }

      // Accounts created before salted hashing are upgraded on first login.
      if (stored != null && !stored.startsWith('v2:')) {
        await db.update(
          'users',
          {'password_hash': await _newHash(password)},
          where: 'phone = ?',
          whereArgs: [normalizedPhone],
        );
      }

      _currentUser = user;
      await _saveSession(user.userId);

      return LoginResult.success(user);
    } catch (e) {
      return LoginResult.failure('Login failed: ${e.toString()}');
    }
  }

  // ---------------------------------------------------------------------------
  // LOGOUT
  // ---------------------------------------------------------------------------
  Future<void> logout() async {
    _currentUser = null;
    // Secure storage is NOT wiped here: it also holds the admin's saved AI keys.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.keyIsLoggedIn, false);
    await prefs.remove(AppConstants.keyUserId);
  }

  // ---------------------------------------------------------------------------
  // RESTORE SESSION ON APP START
  // ---------------------------------------------------------------------------
  Future<UserModel?> restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isLoggedIn = prefs.getBool(AppConstants.keyIsLoggedIn) ?? false;
      if (!isLoggedIn) return null;

      final userId = prefs.getString(AppConstants.keyUserId);
      if (userId == null) return null;

      final user = await _db.getUserByPublicId(userId);
      if (user != null) {
        _currentUser = user;
      }
      return user;
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // PASSWORD RESET — SECURITY QUESTION FLOW
  // ---------------------------------------------------------------------------

  /// Returns the security question stored for a phone number, or null if not found.
  Future<String?> getSecurityQuestion(String phone) async {
    try {
      final normalizedPhone = _normalizePhone(phone);
      final db = await _db.database;
      final rows = await db.query(
        'users',
        columns: ['security_question'],
        where: 'phone = ?',
        whereArgs: [normalizedPhone],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return rows.first['security_question'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// Returns true if the provided answer matches the stored hash for that phone.
  Future<bool> verifySecurityAnswer(String phone, String answer) async {
    try {
      final normalizedPhone = _normalizePhone(phone);
      final db = await _db.database;
      final rows = await db.query(
        'users',
        columns: ['security_answer_hash'],
        where: 'phone = ?',
        whereArgs: [normalizedPhone],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final stored = rows.first['security_answer_hash'] as String?;
      if (stored == null || stored.isEmpty) return false;
      // Accept the current normalisation (trim, lowercase, collapse spaces)
      // and the older one (trim, lowercase) so existing accounts still work.
      final current = _normalizeAnswer(answer);
      if (await _verify(current, stored)) return true;
      final older = answer.trim().toLowerCase();
      return older != current && await _verify(older, stored);
    } catch (_) {
      return false;
    }
  }

  /// Sets or changes the security question. Requires the current password.
  Future<bool> setSecurityQuestion(String phone, String currentPassword,
      String question, String answer) async {
    try {
      if (question.trim().isEmpty || answer.trim().length < 2) return false;
      final normalizedPhone = _normalizePhone(phone);
      final db = await _db.database;
      final rows = await db.query(
        'users',
        columns: ['password_hash'],
        where: 'phone = ?',
        whereArgs: [normalizedPhone],
        limit: 1,
      );
      if (rows.isEmpty ||
          !await _verify(currentPassword, rows.first['password_hash'] as String?)) {
        return false;
      }
      await db.update(
        'users',
        {
          'security_question': question,
          'security_answer_hash': await _newHash(_normalizeAnswer(answer)),
        },
        where: 'phone = ?',
        whereArgs: [normalizedPhone],
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Resets the password for the given phone number after security answer verified.
  Future<bool> resetPassword(String phone, String newPassword) async {
    try {
      final normalizedPhone = _normalizePhone(phone);
      final newHash = await _newHash(newPassword);
      final db = await _db.database;
      final count = await db.update(
        'users',
        {'password_hash': newHash},
        where: 'phone = ?',
        whereArgs: [normalizedPhone],
      );
      return count > 0;
    } catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // PUBLIC HELPERS — used by AuthProvider
  // ---------------------------------------------------------------------------

  /// Salted, slow hash for a NEW password.
  Future<String> hashPassword(String password) => _newHash(password);

  /// True if [plain] is the correct password for the account with [userId].
  Future<bool> checkPasswordForUserId(String userId, String plain) async {
    final db = await _db.database;
    final rows = await db.query('users',
        columns: ['password_hash'],
        where: 'user_id = ?',
        whereArgs: [userId],
        limit: 1);
    if (rows.isEmpty) return false;
    return _verify(plain, rows.first['password_hash'] as String?);
  }

  Future<dynamic> getDatabase() => _db.database;

  // ---------------------------------------------------------------------------
  // DISTRICT REGION RESOLUTION
  // ---------------------------------------------------------------------------
  Future<_RegionResult> _resolveRegion(
      String district, String province) async {
    final region = ZimbabweDistricts.getRegion(district);
    if (region != null) {
      return _RegionResult(region: region, isResolved: true);
    }

    final learned = await _db.getLearnedDistrict(district);
    if (learned != null) {
      return _RegionResult(
          region: learned['agro_region'], isResolved: true);
    }

    return _RegionResult(isResolved: false);
  }

  // ---------------------------------------------------------------------------
  // USER_ID GENERATION
  // ---------------------------------------------------------------------------
  String _generateUserId(String districtCode, int number) {
    final paddedNumber =
        number.toString().padLeft(AppConstants.userIdLength, '0');
    return '${AppConstants.userIdPrefix}-${districtCode.toUpperCase()}-$paddedNumber';
  }

  String _generateInternalId() {
    final random = Random.secure();
    final values = List<int>.generate(16, (_) => random.nextInt(256));
    return values
        .map((v) => v.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  // ---------------------------------------------------------------------------
  // PRIVATE HELPERS
  // ---------------------------------------------------------------------------
  // Stored format: "v2:<iterations>:<salt base64>:<hash base64>" (PBKDF2-HMAC-
  // SHA256, random 16-byte salt). Older accounts hold a plain 64-character
  // SHA-256 hex string; they still log in and are upgraded automatically.
  static const int _pbkdf2Iterations = 10000;

  Future<String> _newHash(String input) async {
    final rnd = Random.secure();
    final salt = List<int>.generate(16, (_) => rnd.nextInt(256));
    final dk = await compute(
        _pbkdf2Isolate, <dynamic>[input, salt, _pbkdf2Iterations, 32]);
    return 'v2:$_pbkdf2Iterations:${base64Encode(salt)}:${base64Encode(dk)}';
  }

  Future<bool> _verify(String input, String? stored) async {
    if (stored == null || stored.isEmpty) return false;
    if (stored.startsWith('v2:')) {
      final parts = stored.split(':');
      if (parts.length != 4) return false;
      final iterations = int.tryParse(parts[1]);
      if (iterations == null || iterations < 1000 || iterations > 2000000) {
        return false;
      }
      try {
        final salt = base64Decode(parts[2]);
        final expected = base64Decode(parts[3]);
        final actual = await compute(
            _pbkdf2Isolate, <dynamic>[input, salt, iterations, expected.length]);
        return _constantTimeEquals(actual, expected);
      } catch (_) {
        return false;
      }
    }
    // Legacy unsalted SHA-256
    final legacy = sha256.convert(utf8.encode(input)).toString();
    return _constantTimeEquals(utf8.encode(legacy), utf8.encode(stored));
  }

  bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  String _normalizeAnswer(String answer) =>
      answer.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  String _normalizePhone(String phone) {
    phone = phone.trim().replaceAll(' ', '').replaceAll('-', '');
    if (phone.startsWith('+')) phone = phone.substring(1);
    if (phone.startsWith('0')) phone = '263${phone.substring(1)}';
    if (!phone.startsWith('263')) phone = '263$phone';
    return phone;
  }

  Future<void> _saveSession(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.keyIsLoggedIn, true);
    await prefs.setString(AppConstants.keyUserId, userId);
  }
}

// ---------------------------------------------------------------------------
// RESULT CLASSES
// ---------------------------------------------------------------------------
class RegistrationResult {
  final bool isSuccess;
  final UserModel? user;
  final String? errorMessage;
  final bool isUnknownDistrict;
  final String? unknownDistrictName;

  const RegistrationResult._({
    required this.isSuccess,
    this.user,
    this.errorMessage,
    this.isUnknownDistrict = false,
    this.unknownDistrictName,
  });

  factory RegistrationResult.success(UserModel user) =>
      RegistrationResult._(isSuccess: true, user: user);

  factory RegistrationResult.failure(String message) =>
      RegistrationResult._(isSuccess: false, errorMessage: message);

  factory RegistrationResult.unknownDistrict(String districtName) =>
      RegistrationResult._(
        isSuccess: false,
        isUnknownDistrict: true,
        unknownDistrictName: districtName,
        errorMessage:
            'District "$districtName" is not in our system yet. It will be reviewed and added.',
      );
}

class LoginResult {
  final bool isSuccess;
  final UserModel? user;
  final String? errorMessage;

  const LoginResult._({
    required this.isSuccess,
    this.user,
    this.errorMessage,
  });

  factory LoginResult.success(UserModel user) =>
      LoginResult._(isSuccess: true, user: user);

  factory LoginResult.failure(String message) =>
      LoginResult._(isSuccess: false, errorMessage: message);
}

class _RegionResult {
  final String? region;
  final bool isResolved;
  const _RegionResult({this.region, required this.isResolved});
}

/// Runs in a background isolate so hashing never freezes the screen.
List<int> _pbkdf2Isolate(List<dynamic> args) {
  final password = args[0] as String;
  final salt = (args[1] as List).cast<int>();
  final iterations = args[2] as int;
  final length = args[3] as int;
  final hmac = Hmac(sha256, utf8.encode(password));
  final blocks = (length / 32).ceil();
  final out = <int>[];
  for (var block = 1; block <= blocks; block++) {
    var u = hmac.convert([
      ...salt,
      (block >> 24) & 0xff,
      (block >> 16) & 0xff,
      (block >> 8) & 0xff,
      block & 0xff,
    ]).bytes;
    final t = List<int>.from(u);
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < t.length; j++) {
        t[j] ^= u[j];
      }
    }
    out.addAll(t);
  }
  return out.sublist(0, length);
}
