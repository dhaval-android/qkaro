import '../../domain/models/salon.dart';

/// API Data Transfer Object mapping QKaro's `about_data` payload to [Salon].
class SalonDto {
  /// Creates a [SalonDto] from parsed `about_data` fields.
  const SalonDto({
    required this.profileId,
    required this.sequenceNo,
    this.salonUserId = '',
    required this.name,
    required this.welcomeTag,
    required this.experience,
    required this.performance,
    required this.emergencyPhone,
    required this.address,
    this.city = '',
    required this.weekdayHours,
    required this.saturdayHours,
    required this.sundayHours,
    required this.advanceAmount,
    required this.taxAmount,
    required this.platformFee,
    required this.totalAmount,
    required this.mobileBannerImage,
    required this.rawJson,
    this.isOpen,
    this.minimumDuration = 0,
  });

  static int _readInt(dynamic value, {int fallback = 0}) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim()) ?? fallback;
    return fallback;
  }

  /// Safely extracts a trimmed string from Odoo JSON fields (treating `false`/`null` as empty).
  static String _readString(dynamic value, {String fallback = ''}) {
    if (value == null || value is bool) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  /// Safely parses `is_open` / `open_close_status` values (`bool`, `num`, `'open'`/`'close'`).
  static bool? _readOptionalBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.toLowerCase().trim();
      if (normalized == 'true' ||
          normalized == '1' ||
          normalized == 'open' ||
          normalized == 'opened' ||
          normalized == 'yes') {
        return true;
      }
      if (normalized == 'false' ||
          normalized == '0' ||
          normalized == 'close' ||
          normalized == 'closed' ||
          normalized == 'no') {
        return false;
      }
    }
    return null;
  }

  /// Parses the backend `about_data` JSON object defensively.
  factory SalonDto.fromJson(Map<String, dynamic> json) {
    final advance = (json['advance_amount'] as num?)?.toDouble() ?? 0.0;
    final tax = (json['tax_amount'] as num?)?.toDouble() ?? 0.0;
    final platform =
        ((json['Platform_fee'] ?? json['platform_fee']) as num?)?.toDouble() ??
            0.0;
    final total = (json['total_amount'] as num?)?.toDouble() ??
        (advance + tax + platform);

    return SalonDto(
      profileId: (json['profile_id'] as num?)?.toInt() ?? 0,
      sequenceNo: _readString(
        json['reference no'] ?? json['reference_no'] ?? json['sequence_no'],
      ),
      salonUserId: _readString(json['salon_user_id'] ?? json['user_id']),
      name: _readString(json['name'], fallback: 'QKaro Salon'),
      welcomeTag: _readString(
        json['welcome_tag'],
        fallback: 'Welcome to Salon',
      ),
      experience: _readString(json['experince'] ?? json['experience']),
      performance: _readString(json['Performance'] ?? json['performance']),
      emergencyPhone: _readString(json['emergency_phone']),
      address: _readString(json['address']),
      city: _readString(json['city'] ?? json['salon_city']),
      weekdayHours: _readString(
        json['weekday_hours'],
        fallback: '10:00 AM - 10:00 PM',
      ),
      saturdayHours: _readString(
        json['saturday_hours'],
        fallback: '10:00 AM - 10:00 PM',
      ),
      sundayHours: _readString(
        json['sunday_hours'],
        fallback: '10:00 AM - 10:00 PM',
      ),
      advanceAmount: advance,
      taxAmount: tax,
      platformFee: platform,
      totalAmount: total,
      mobileBannerImage: _readString(
        json['mobile_baner_image'] ?? json['mobile_banner_image'],
      ),
      isOpen: _readOptionalBool(
            json['is_open'] ??
                json['open_close_status'] ??
                json['open_status'] ??
                json['is_salon_open'] ??
                json['salon_open'] ??
                json['open_close'] ??
                json['salon_status'],
          ) ??
          _readOptionalBool(json['status']),
      minimumDuration: _readInt(json['minimum_duration']),
      rawJson: Map<String, dynamic>.from(json),
    );
  }

  /// Numeric backend salon profile ID.
  final int profileId;

  /// Reference sequence number (`reference no`).
  final String sequenceNo;

  /// Salon login/owner user identifier (`salon_user_id`).
  final String salonUserId;

  /// Salon display name.
  final String name;

  /// Welcome tagline.
  final String welcomeTag;

  /// Experience string (`experince`).
  final String experience;

  /// Performance label (`Performance`).
  final String performance;

  /// Emergency / front-desk phone number.
  final String emergencyPhone;

  /// Full salon address.
  final String address;

  /// City name of the salon (`city`).
  final String city;

  /// Mon-Fri hours.
  final String weekdayHours;

  /// Saturday hours.
  final String saturdayHours;

  /// Sunday hours.
  final String sundayHours;

  /// Base advance fee.
  final double advanceAmount;

  /// Tax component.
  final double taxAmount;

  /// Platform fee (`Platform_fee`).
  final double platformFee;

  /// Precomputed total amount (`total_amount`).
  final double totalAmount;

  /// Mobile banner photo URL (`mobile_baner_image`).
  final String mobileBannerImage;

  /// Server `is_open` override flag when present.
  final bool? isOpen;

  /// Fallback duration in minutes when no service is selected (`minimum_duration`).
  final int minimumDuration;

  /// Original JSON map preserved for local storage caching.
  final Map<String, dynamic> rawJson;

  /// Serializes this DTO back into a JSON map suitable for local caching.
  Map<String, dynamic> toJson() => <String, dynamic>{
        ...rawJson,
        'profile_id': profileId,
        'reference no': sequenceNo,
        'salon_user_id': salonUserId,
        'name': name,
        'welcome_tag': welcomeTag,
        'experince': experience,
        'Performance': performance,
        'emergency_phone': emergencyPhone,
        'address': address,
        'city': city,
        'weekday_hours': weekdayHours,
        'saturday_hours': saturdayHours,
        'sunday_hours': sundayHours,
        'advance_amount': advanceAmount,
        'tax_amount': taxAmount,
        'Platform_fee': platformFee,
        'total_amount': totalAmount,
        'mobile_baner_image': mobileBannerImage,
        if (isOpen != null) 'is_open': isOpen,
        'minimum_duration': minimumDuration,
      };

  /// Converts this DTO into an immutable [Salon] domain entity.
  Salon toDomain() => Salon(
        profileId: profileId,
        sequenceNo: sequenceNo,
        salonUserId: salonUserId,
        name: name,
        tagline: welcomeTag,
        address: address,
        city: city,
        emergencyPhone: emergencyPhone,
        experienceYearsText: experience,
        performanceLabel: performance,
        weekdayHours: weekdayHours,
        saturdayHours: saturdayHours,
        sundayHours: sundayHours,
        advanceAmount: advanceAmount,
        taxAmount: taxAmount,
        platformFee: platformFee,
        totalAmount: totalAmount,
        imageUrl: mobileBannerImage,
        isOpen: isOpen,
        minimumDuration: minimumDuration,
      );
}

/// Search match returned inside `profile_data` from `/api/qkaro/salon/search`.
class SalonSearchProfileDto {
  /// Creates a [SalonSearchProfileDto].
  const SalonSearchProfileDto({
    required this.profileId,
    required this.name,
    required this.welcomeTag,
    required this.sequenceNo,
    required this.salonUserId,
    this.city = '',
  });

  /// Parses `profile_data` returned by `/api/qkaro/salon/search`.
  factory SalonSearchProfileDto.fromJson(Map<String, dynamic> json) {
    return SalonSearchProfileDto(
      profileId: ((json['id'] ?? json['profile_id']) as num?)?.toInt() ?? 0,
      name: (json['name'] ?? '').toString().trim(),
      welcomeTag: (json['welcome_tag'] ?? 'Welcome to Salon').toString().trim(),
      sequenceNo: (json['sequence_no'] ?? '').toString().trim(),
      salonUserId:
          (json['salon_user_id'] ?? json['salon_id'] ?? '').toString().trim(),
      city: (json['city'] ?? json['salon_city'] ?? json['address'] ?? '')
          .toString()
          .trim(),
    );
  }

  /// Matched salon `id` / `profile_id`.
  final int profileId;

  /// Display name of the matched salon.
  final String name;

  /// Welcome tagline (`welcome_tag`).
  final String welcomeTag;

  /// Sequence reference (`sequence_no`).
  final String sequenceNo;

  /// User ID (`salon_id` / `salon_user_id`).
  final String salonUserId;

  /// City or short address label if included by search response.
  final String city;

  /// Maps this search DTO to a domain [SalonSearchResult].
  SalonSearchResult toDomain() => SalonSearchResult(
        profileId: profileId,
        name: name.isEmpty ? 'QKaro Salon' : name,
        tagline: welcomeTag.isEmpty ? 'Welcome to Salon' : welcomeTag,
        sequenceNo: sequenceNo,
        salonUserId: salonUserId,
        city: city,
      );
}
