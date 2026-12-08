import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Local key-value persistence wrapper backed by [SharedPreferences].
///
/// Persists the resolved salon (`about_data`) and latest active token (`token_data`)
/// across app restarts on Android, iOS, and Web so returning users land directly
/// on the Salon Home screen without re-scanning the QR code until reset.
class LocalStorageService {
  /// Creates a [LocalStorageService] wrapping an optional [SharedPreferences] instance.
  LocalStorageService({this._prefs});

  static const String _cachedSalonKey = 'qkaro_cached_salon_about_data';
  static const String _cachedServicesKey = 'qkaro_cached_salon_services_data';
  static const String _cachedTokenKey = 'qkaro_cached_active_token_data';
  static const String _savedQueIdKey = 'qkaro_saved_queu_id';
  static const String _savedTokenNumberKey = 'qkaro_saved_token_number';
  static const String _savedTokenProfileIdKey = 'qkaro_saved_token_profile_id';
  static const String _cachedPartnerOwnerKey = 'qkaro_cached_partner_owner';

  SharedPreferences? _prefs;

  /// Lazily resolves and caches the [SharedPreferences] singleton.
  Future<SharedPreferences> _instance() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  /// Persists the raw `about_data` JSON map for instant startup restoration.
  Future<void> saveSalonJson(Map<String, dynamic> aboutDataJson) async {
    final prefs = await _instance();
    await prefs.setString(_cachedSalonKey, jsonEncode(aboutDataJson));
  }

  /// Reads the cached `about_data` JSON map, or `null` when none is saved.
  Future<Map<String, dynamic>?> readSalonJson() async {
    final prefs = await _instance();
    final raw = prefs.getString(_cachedSalonKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  /// Persists the salon services catalog offline for the active salon.
  Future<void> saveSalonServicesJson({
    required int profileId,
    String salonUserId = '',
    String sequenceNo = '',
    required List<Map<String, dynamic>> services,
  }) async {
    final prefs = await _instance();
    await prefs.setString(
      _cachedServicesKey,
      jsonEncode(<String, dynamic>{
        'profile_id': profileId,
        'salon_user_id': salonUserId.trim(),
        'sequence_no': sequenceNo.trim(),
        'services': services,
      }),
    );
  }

  /// Reads the offline-cached salon services payload, or `null` when absent.
  Future<Map<String, dynamic>?> readSalonServicesJson() async {
    final prefs = await _instance();
    final raw = prefs.getString(_cachedServicesKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  /// Clears only the saved salon services cache.
  Future<void> clearSalonServices() async {
    final prefs = await _instance();
    await prefs.remove(_cachedServicesKey);
  }

  static int? _parseOptionalPositiveInt(dynamic value) {
    if (value == null || value is bool) return null;
    if (value is num) {
      final parsed = value.toInt();
      return parsed > 0 ? parsed : null;
    }
    final parsed = int.tryParse(value.toString().trim());
    return (parsed != null && parsed > 0) ? parsed : null;
  }

  static String? _parseNonEmptyString(dynamic value) {
    if (value == null || value is bool) return null;
    final text = value.toString().trim();
    return text.isNotEmpty ? text : null;
  }

  /// Explicitly saves booked token identifiers (`queu_id` and `token_number`)
  /// for quick restoration across screens and restarts.
  Future<void> saveBookedTokenIdentity({
    required int queuId,
    required String tokenNumber,
    int? profileId,
  }) async {
    final prefs = await _instance();
    if (queuId > 0) {
      await prefs.setInt(_savedQueIdKey, queuId);
    }
    final cleanedNumber = tokenNumber.trim();
    if (cleanedNumber.isNotEmpty) {
      await prefs.setString(_savedTokenNumberKey, cleanedNumber);
    }
    if (profileId != null && profileId > 0) {
      await prefs.setInt(_savedTokenProfileIdKey, profileId);
    }
  }

  /// Reads the saved `queu_id` of the latest booked token, if available.
  Future<int?> readSavedQueId() async {
    final prefs = await _instance();
    final direct = prefs.getInt(_savedQueIdKey);
    if (direct != null && direct > 0) return direct;
    final cached = await readActiveTokenJson();
    return _parseOptionalPositiveInt(
      cached?['queu_id'] ??
          cached?['que_id'] ??
          cached?['queue_id'] ??
          cached?['id'],
    );
  }

  /// Reads the saved display token number (e.g. `009`) of the latest booked token.
  Future<String?> readSavedTokenNumber() async {
    final prefs = await _instance();
    final direct = prefs.getString(_savedTokenNumberKey)?.trim();
    if (direct != null && direct.isNotEmpty) return direct;
    final cached = await readActiveTokenJson();
    return _parseNonEmptyString(
      cached?['queu_number'] ??
          cached?['token_number'] ??
          cached?['queue_number'],
    );
  }

  /// Reads the salon `profile_id` linked with the saved token, if stored.
  Future<int?> readSavedTokenProfileId() async {
    final prefs = await _instance();
    final direct = prefs.getInt(_savedTokenProfileIdKey);
    if (direct != null && direct > 0) return direct;
    final cached = await readActiveTokenJson();
    return _parseOptionalPositiveInt(cached?['profile_id']);
  }

  /// Persists the latest confirmed `token_data` JSON map plus `queu_id` and
  /// `queu_number` for live queue matching.
  Future<void> saveActiveTokenJson(Map<String, dynamic> tokenDataJson) async {
    final prefs = await _instance();
    await prefs.setString(_cachedTokenKey, jsonEncode(tokenDataJson));

    final queuId = _parseOptionalPositiveInt(
          tokenDataJson['queu_id'] ??
              tokenDataJson['que_id'] ??
              tokenDataJson['queue_id'] ??
              tokenDataJson['id'],
        ) ??
        0;
    final tokenNumber = _parseNonEmptyString(
          tokenDataJson['queu_number'] ??
              tokenDataJson['token_number'] ??
              tokenDataJson['queue_number'],
        ) ??
        '';
    final profileId = _parseOptionalPositiveInt(tokenDataJson['profile_id']);
    await saveBookedTokenIdentity(
      queuId: queuId,
      tokenNumber: tokenNumber,
      profileId: profileId,
    );
  }

  /// Reads the cached `token_data` JSON map, or `null` if no active token exists.
  Future<Map<String, dynamic>?> readActiveTokenJson() async {
    final prefs = await _instance();
    final raw = prefs.getString(_cachedTokenKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  /// Clears only the saved active token without resetting the active salon.
  Future<void> clearActiveToken() async {
    final prefs = await _instance();
    await prefs.remove(_cachedTokenKey);
    await prefs.remove(_savedQueIdKey);
    await prefs.remove(_savedTokenNumberKey);
    await prefs.remove(_savedTokenProfileIdKey);
  }

  /// Persists the authenticated partner account JSON map when "Keep registered" is enabled.
  Future<void> savePartnerOwnerJson(Map<String, dynamic> partnerJson) async {
    final prefs = await _instance();
    await prefs.setString(_cachedPartnerOwnerKey, jsonEncode(partnerJson));
  }

  /// Reads the cached partner account JSON map, or `null` when signed out.
  Future<Map<String, dynamic>?> readPartnerOwnerJson() async {
    final prefs = await _instance();
    final raw = prefs.getString(_cachedPartnerOwnerKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  /// Clears only the persisted partner owner session.
  Future<void> clearPartnerOwner() async {
    final prefs = await _instance();
    await prefs.remove(_cachedPartnerOwnerKey);
  }

  /// Clears all saved salon, services, and token data so the app returns to QR scanning.
  Future<void> clearAll() async {
    final prefs = await _instance();
    await prefs.remove(_cachedSalonKey);
    await prefs.remove(_cachedServicesKey);
    await prefs.remove(_cachedTokenKey);
    await prefs.remove(_savedQueIdKey);
    await prefs.remove(_savedTokenNumberKey);
    await prefs.remove(_savedTokenProfileIdKey);
  }
}
