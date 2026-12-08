import 'package:equatable/equatable.dart';

import '../../core/utils/formatters.dart';

/// Represents a single day or day-group operating schedule for a salon.
class SalonDaySchedule extends Equatable {
  /// Creates a [SalonDaySchedule] entry.
  const SalonDaySchedule({
    required this.dayName,
    required this.hoursRange,
    this.isToday = false,
  });

  /// Display name of the weekday or range (e.g., `Monday - Friday`).
  final String dayName;

  /// Operating hours label (e.g., `10:00 AM - 10:00 PM`).
  final String hoursRange;

  /// Whether this entry applies to the current weekday.
  final bool isToday;

  @override
  List<Object?> get props => <Object?>[dayName, hoursRange, isToday];
}

/// Core domain entity describing a salon resolved from `/api/qkaro/salon/about/us`.
class Salon extends Equatable {
  /// Creates an immutable [Salon] domain model.
  const Salon({
    required this.profileId,
    required this.sequenceNo,
    this.salonUserId = '',
    required this.name,
    required this.tagline,
    required this.address,
    this.city = '',
    required this.emergencyPhone,
    required this.experienceYearsText,
    required this.performanceLabel,
    required this.weekdayHours,
    required this.saturdayHours,
    required this.sundayHours,
    required this.advanceAmount,
    required this.taxAmount,
    required this.platformFee,
    required this.totalAmount,
    required this.imageUrl,
    this.isOpen,
    this.minimumDuration = 0,
  });

  /// Numeric backend salon profile ID (`profile_id`).
  final int profileId;

  /// Unique salon reference/sequence code (`reference no`, e.g., `QK-00002`).
  final String sequenceNo;

  /// Salon login/owner user identifier (`salon_user_id`, e.g., `maruti@gmail.com`).
  final String salonUserId;

  /// Display name of the salon (e.g., `Maruti Salon`).
  final String name;

  /// Welcome tagline (`welcome_tag`, e.g., `Welcome to Salon`).
  final String tagline;

  /// Full street address (`address`).
  final String address;

  /// City name of the salon (`city`).
  final String city;

  /// Front-desk or emergency phone (`emergency_phone`).
  final String emergencyPhone;

  /// Experience string from API (`experince`, e.g., `5`).
  final String experienceYearsText;

  /// Performance / satisfaction highlight (`Performance`, e.g., `99% Satisfaction`).
  final String performanceLabel;

  /// Weekday operating hours (`weekday_hours`).
  final String weekdayHours;

  /// Saturday operating hours (`saturday_hours`).
  final String saturdayHours;

  /// Sunday operating hours (`sunday_hours`).
  final String sundayHours;

  /// Base advance booking fee (`advance_amount`).
  final double advanceAmount;

  /// Tax component (`tax_amount`).
  final double taxAmount;

  /// Platform convenience fee (`Platform_fee`).
  final double platformFee;

  /// Total payable booking amount (`total_amount`).
  final double totalAmount;

  /// Banner image URL (`mobile_baner_image`).
  final String imageUrl;

  /// Server `is_open` status (`false` = closed, `true`/`null` = open).
  final bool? isOpen;

  /// Fallback token duration in minutes when no service is chosen (`minimum_duration`).
  final int minimumDuration;

  /// Returns today's operating hours based on the current day of the week.
  String get todayHours {
    final weekday = DateTime.now().weekday;
    if (weekday == DateTime.saturday) return saturdayHours;
    if (weekday == DateTime.sunday) return sundayHours;
    return weekdayHours;
  }

  /// Current open/close status driven by the server's `about` response rather
  /// than day-specific timeline hours.
  SalonOpenStatus openStatusAt([DateTime? now]) {
    return isOpen == false
        ? SalonOpenStatus.alreadyClosed
        : SalonOpenStatus.open;
  }

  /// Concise hours summary displayed on the Salon Detail hero card.
  String get hoursSummary => 'Today: $todayHours • Mon - Sun';

  /// Builds structured schedule rows from the API's weekday/weekend fields.
  List<SalonDaySchedule> get scheduleRows {
    final weekday = DateTime.now().weekday;
    return <SalonDaySchedule>[
      SalonDaySchedule(
        dayName: 'Mon - Fri',
        hoursRange: weekdayHours,
        isToday: weekday >= DateTime.monday && weekday <= DateTime.friday,
      ),
      SalonDaySchedule(
        dayName: 'Saturday',
        hoursRange: saturdayHours,
        isToday: weekday == DateTime.saturday,
      ),
      SalonDaySchedule(
        dayName: 'Sunday',
        hoursRange: sundayHours,
        isToday: weekday == DateTime.sunday,
      ),
    ];
  }

  /// Short neighborhood/city preview combining [address] and [city].
  String get shortAddress => Formatters.addressWithCity(address, city);

  /// Non-empty route identifier preferring [salonUserId], then [profileId].
  String get preferredRouteCode => salonUserId.isNotEmpty
      ? salonUserId
      : (profileId > 0 ? '$profileId' : sequenceNo);

  /// User-facing salon identifier preferring [salonUserId].
  String get displayId =>
      salonUserId.isNotEmpty ? salonUserId : (profileId > 0 ? '$profileId' : '');

  @override
  List<Object?> get props => <Object?>[
        profileId,
        sequenceNo,
        salonUserId,
        name,
        tagline,
        address,
        city,
        emergencyPhone,
        experienceYearsText,
        performanceLabel,
        weekdayHours,
        saturdayHours,
        sundayHours,
        advanceAmount,
        taxAmount,
        platformFee,
        totalAmount,
        imageUrl,
        isOpen,
        minimumDuration,
      ];
}

/// Lightweight salon summary returned by `/api/qkaro/salon/search`.
class SalonSearchResult extends Equatable {
  /// Creates a [SalonSearchResult] match.
  const SalonSearchResult({
    required this.profileId,
    required this.name,
    this.tagline = 'Welcome to Salon',
    this.sequenceNo = '',
    this.salonUserId = '',
    this.city = '',
  });

  /// Numeric backend salon profile ID (`profile_id`).
  final int profileId;

  /// Display name of the matched salon.
  final String name;

  /// Welcome tagline (`welcome_tag`).
  final String tagline;

  /// Sequence reference (`sequence_no`), if present.
  final String sequenceNo;

  /// Salon owner/login identifier (`salon_user_id`).
  final String salonUserId;

  /// City or location label if returned by backend search.
  final String city;

  /// Best non-empty identifier to resolve `/api/qkaro/salon/about/us`.
  String get preferredLookup {
    if (salonUserId.isNotEmpty) return salonUserId;
    return profileId > 0 ? '$profileId' : name;
  }

  /// Display identifier shown in search result cards.
  String get displayCode => salonUserId.isNotEmpty ? salonUserId : '';

  @override
  List<Object?> get props => <Object?>[
        profileId,
        name,
        tagline,
        sequenceNo,
        salonUserId,
        city,
      ];
}
