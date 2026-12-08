import 'package:equatable/equatable.dart';

import '../../core/utils/formatters.dart';

/// Business category choices displayed during Partner Salon Profile Setup.
enum SalonCategoryType {
  /// Full-service unisex salon.
  unisex('unisex', 'Unisex Salon'),

  /// Men's grooming & barber shop.
  mensBarber('mens_barber', "Men's Barber"),

  /// Women's beauty parlour.
  womensParlour('womens_parlour', "Women's Parlour"),

  /// Spa and wellness center.
  spaWellness('spa_wellness', 'Spa & Wellness');

  const SalonCategoryType(this.apiValue, this.label);

  /// Backend identifier.
  final String apiValue;

  /// Pill label shown in the onboarding UI.
  final String label;

  /// Parses an API category string into [SalonCategoryType].
  static SalonCategoryType fromApi(String raw) {
    return SalonCategoryType.values.firstWhere(
      (c) => c.apiValue.toLowerCase() == raw.toLowerCase(),
      orElse: () => SalonCategoryType.unisex,
    );
  }
}

/// Represents a single salon gallery photo uploaded to `/api/qkaro/salon/add/gallery`.
class PartnerGalleryImage extends Equatable {
  /// Creates a [PartnerGalleryImage].
  const PartnerGalleryImage({
    required this.name,
    required this.imageBase64,
  });

  /// Display title or caption of the salon photo (`name`).
  final String name;

  /// Raw Base64 image data or remote URL (`image`).
  final String imageBase64;

  @override
  List<Object?> get props => <Object?>[name, imageBase64];
}

/// Payload captured on the Salon Profile Setup registration screen before OTP.
class PartnerRegistrationRequest extends Equatable {
  /// Creates a [PartnerRegistrationRequest].
  const PartnerRegistrationRequest({
    required this.salonName,
    required this.ownerName,
    required this.mobileNumber,
    required this.username,
    required this.password,
    required this.address,
    this.city = '',
    required this.category,
    this.aboutSalon = '',
    this.weekdayHours = '09:00 AM - 08:00 PM',
    this.saturdayHours = '09:00 AM - 09:00 PM',
    this.sundayHours = '10:00 AM - 06:00 PM',
    this.bankName = '',
    this.bankAccountNumber = '',
    this.ifscCode = '',
    this.bannerImageBase64 = '',
  });

  /// Registered salon display name (`salon_name`).
  final String salonName;

  /// Owner or manager full name (`owner_name`).
  final String ownerName;

  /// 10-digit mobile number for registration (`mobile_number`).
  final String mobileNumber;

  /// Chosen login username / user ID (`salon_user_id`).
  final String username;

  /// Plaintext password transmitted over HTTPS during registration (`password`).
  final String password;

  /// Full physical street address of the salon (`address`).
  final String address;

  /// City name of the salon (`city`).
  final String city;

  /// Selected salon category.
  final SalonCategoryType category;

  /// Short description of the salon (`about_salon`).
  final String aboutSalon;

  /// Weekday operating hours (`weekday_hours`).
  final String weekdayHours;

  /// Saturday operating hours (`saturday_hours`).
  final String saturdayHours;

  /// Sunday operating hours (`sunday_hours`).
  final String sundayHours;

  /// Settlement bank name (`bank_name`).
  final String bankName;

  /// Settlement bank account number (`bank_account_number`).
  final String bankAccountNumber;

  /// Bank IFSC code (`ifsc_code`).
  final String ifscCode;

  /// Optional Base64-encoded storefront or banner photo (`banner_image`).
  final String bannerImageBase64;

  /// Returns an updated copy of [PartnerRegistrationRequest].
  PartnerRegistrationRequest copyWith({
    String? mobileNumber,
    String? city,
  }) {
    return PartnerRegistrationRequest(
      salonName: salonName,
      ownerName: ownerName,
      mobileNumber: mobileNumber ?? this.mobileNumber,
      username: username,
      password: password,
      address: address,
      city: city ?? this.city,
      category: category,
      aboutSalon: aboutSalon,
      weekdayHours: weekdayHours,
      saturdayHours: saturdayHours,
      sundayHours: sundayHours,
      bankName: bankName,
      bankAccountNumber: bankAccountNumber,
      ifscCode: ifscCode,
      bannerImageBase64: bannerImageBase64,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        salonName,
        ownerName,
        mobileNumber,
        username,
        password,
        address,
        city,
        category,
        aboutSalon,
        weekdayHours,
        saturdayHours,
        sundayHours,
        bankName,
        bankAccountNumber,
        ifscCode,
        bannerImageBase64,
      ];
}

  /// Authenticated salon partner account persisted across Partner Portal sessions.
class PartnerAccount extends Equatable {
  /// Creates an immutable [PartnerAccount].
  const PartnerAccount({
    required this.ownerId,
    required this.profileId,
    required this.sequenceNo,
    required this.salonName,
    required this.ownerName,
    required this.username,
    required this.mobileNumber,
    required this.address,
    this.city = '',
    required this.category,
    this.tagline = 'Welcome to Salon',
    this.aboutSalon = '',
    this.emergencyPhone = '',
    this.weekdayHours = '10:00 AM - 10:00 PM',
    this.saturdayHours = '10:00 AM - 10:00 PM',
    this.sundayHours = '10:00 AM - 10:00 PM',
    this.advanceAmount = 10.0,
    this.taxAmount = 1.0,
    this.platformFee = 1.0,
    this.bankName = '',
    this.bankAccountNumber = '',
    this.ifscCode = '',
    this.bannerImageBase64 = '',
    this.authToken = '',
    this.accountState = 'active',
    this.statusMessage = '',
    this.galleryImages = const <PartnerGalleryImage>[],
    this.isOpen,
    this.manualOpenOverride = false,
    this.minimumDuration = 0,
  });

  /// Backend partner user ID.
  final int ownerId;

  /// Linked salon `profile_id`.
  final int profileId;

  /// Salon QR reference sequence (`QK-00002`, etc.).
  final String sequenceNo;

  /// Salon name.
  final String salonName;

  /// Owner / manager display name.
  final String ownerName;

  /// Partner username (`salon_user_id`).
  final String username;

  /// Verified mobile number (`mobile`).
  final String mobileNumber;

  /// Physical salon address.
  final String address;

  /// City name of the salon (`city`).
  final String city;

  /// Salon business category.
  final SalonCategoryType category;

  /// Short promotional tagline (`welcome_tag`).
  final String tagline;

  /// Descriptive summary of the salon (`about_salon`).
  final String aboutSalon;

  /// Front-desk / emergency contact phone.
  final String emergencyPhone;

  /// Weekday operating hours.
  final String weekdayHours;

  /// Saturday operating hours.
  final String saturdayHours;

  /// Sunday operating hours.
  final String sundayHours;

  /// Base advance amount in INR.
  final double advanceAmount;

  /// Tax component in INR.
  final double taxAmount;

  /// Platform fee in INR.
  final double platformFee;

  /// Payout settlement bank name (`bank_name`).
  final String bankName;

  /// Payout settlement account number (`bank_account_number`).
  final String bankAccountNumber;

  /// Payout bank IFSC code (`ifsc_code`).
  final String ifscCode;

  /// Base64 banner image when uploaded.
  final String bannerImageBase64;

  /// Session auth token for subsequent partner API requests (`token`).
  final String authToken;

  /// Backend registration/approval state (`active`, `waiting`, etc.).
  final String accountState;

  /// Optional informational message returned on registration (`message`).
  final String statusMessage;

  /// Gallery interior/storefront images uploaded by the salon owner.
  final List<PartnerGalleryImage> galleryImages;

  /// Server `is_open` override flag (`false` = manually closed, `null` = auto).
  final bool? isOpen;

  /// `true` when the owner explicitly forced open via the Home toggle even outside
  /// scheduled hours.
  final bool manualOpenOverride;

  /// Fallback duration in minutes when booking without selected services (`minimum_duration`).
  final int minimumDuration;

  /// Total payable advance token fee.
  double get totalAmount => advanceAmount + taxAmount + platformFee;

  /// Non-empty navigation/lookup key preferring [username], then [profileId], then [sequenceNo].
  String get preferredRouteCode => username.isNotEmpty
      ? username
      : (profileId > 0 ? '$profileId' : sequenceNo);

  /// Human-friendly identifier preferring [username] (falling back to [salonName]).
  String get displayIdentifier =>
      username.isNotEmpty ? username : salonName;

  /// Combined address and city preview without duplicating the city name.
  String get fullAddress => Formatters.addressWithCity(address, city);

  /// Today's operating hours range derived from the current day of the week.
  String get todayHours {
    final weekday = DateTime.now().weekday;
    if (weekday == DateTime.saturday) return saturdayHours;
    if (weekday == DateTime.sunday) return sundayHours;
    return weekdayHours;
  }

  /// Current real-time open/closing status using the server `is_open`
  /// response when available, falling back to scheduled hours when `null`.
  SalonOpenStatus openStatusAt([DateTime? now]) {
    if (isOpen != null) {
      return isOpen! ? SalonOpenStatus.open : SalonOpenStatus.alreadyClosed;
    }
    return Formatters.evaluateSalonOpenStatus(todayHours, now: now);
  }

  /// Effective boolean state for the Home Open/Closed switch (`true` = Open).
  bool isEffectivelyOpen([DateTime? now]) =>
      openStatusAt(now) != SalonOpenStatus.alreadyClosed;

  /// Returns an updated copy of [PartnerAccount] after editing salon details.
  PartnerAccount copyWith({
    int? ownerId,
    int? profileId,
    String? sequenceNo,
    String? salonName,
    String? ownerName,
    String? username,
    String? mobileNumber,
    String? address,
    String? city,
    String? tagline,
    String? aboutSalon,
    String? emergencyPhone,
    String? weekdayHours,
    String? saturdayHours,
    String? sundayHours,
    double? advanceAmount,
    double? taxAmount,
    double? platformFee,
    String? bankName,
    String? bankAccountNumber,
    String? ifscCode,
    String? bannerImageBase64,
    String? authToken,
    String? accountState,
    String? statusMessage,
    List<PartnerGalleryImage>? galleryImages,
    bool? isOpen,
    bool? manualOpenOverride,
    int? minimumDuration,
  }) {
    return PartnerAccount(
      ownerId: ownerId ?? this.ownerId,
      profileId: profileId ?? this.profileId,
      sequenceNo: sequenceNo ?? this.sequenceNo,
      salonName: salonName ?? this.salonName,
      ownerName: ownerName ?? this.ownerName,
      username: username ?? this.username,
      mobileNumber: mobileNumber ?? this.mobileNumber,
      address: address ?? this.address,
      city: city ?? this.city,
      category: category,
      tagline: tagline ?? this.tagline,
      aboutSalon: aboutSalon ?? this.aboutSalon,
      emergencyPhone: emergencyPhone ?? this.emergencyPhone,
      weekdayHours: weekdayHours ?? this.weekdayHours,
      saturdayHours: saturdayHours ?? this.saturdayHours,
      sundayHours: sundayHours ?? this.sundayHours,
      advanceAmount: advanceAmount ?? this.advanceAmount,
      taxAmount: taxAmount ?? this.taxAmount,
      platformFee: platformFee ?? this.platformFee,
      bankName: bankName ?? this.bankName,
      bankAccountNumber: bankAccountNumber ?? this.bankAccountNumber,
      ifscCode: ifscCode ?? this.ifscCode,
      bannerImageBase64: bannerImageBase64 ?? this.bannerImageBase64,
      authToken: authToken ?? this.authToken,
      accountState: accountState ?? this.accountState,
      statusMessage: statusMessage ?? this.statusMessage,
      galleryImages: galleryImages ?? this.galleryImages,
      isOpen: isOpen ?? this.isOpen,
      manualOpenOverride: manualOpenOverride ?? this.manualOpenOverride,
      minimumDuration: minimumDuration ?? this.minimumDuration,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        ownerId,
        profileId,
        sequenceNo,
        salonName,
        ownerName,
        username,
        mobileNumber,
        address,
        city,
        category,
        tagline,
        aboutSalon,
        emergencyPhone,
        weekdayHours,
        saturdayHours,
        sundayHours,
        advanceAmount,
        taxAmount,
        platformFee,
        bankName,
        bankAccountNumber,
        ifscCode,
        bannerImageBase64,
        authToken,
        accountState,
        statusMessage,
        galleryImages,
        isOpen,
        manualOpenOverride,
        minimumDuration,
      ];
}

/// Operational snapshot rendered on the Partner Dashboard screen.
class PartnerDashboardStats extends Equatable {
  /// Creates a [PartnerDashboardStats] summary.
  const PartnerDashboardStats({
    required this.activeTokensCount,
    required this.servedTodayCount,
    required this.averageWaitMinutes,
    required this.currentServingToken,
    required this.activeStylistsCount,
    required this.todayRevenueInr,
  });

  /// Number of patrons currently waiting in queue.
  final int activeTokensCount;

  /// Total tokens completed today.
  final int servedTodayCount;

  /// Rolling average wait duration in minutes.
  final int averageWaitMinutes;

  /// Currently active token in chair (`T-022`, `001`, etc.).
  final String currentServingToken;

  /// Number of active stylists/stations on duty.
  final int activeStylistsCount;

  /// Today's collected advance/service revenue in INR.
  final double todayRevenueInr;

  @override
  List<Object?> get props => <Object?>[
        activeTokensCount,
        servedTodayCount,
        averageWaitMinutes,
        currentServingToken,
        activeStylistsCount,
        todayRevenueInr,
      ];
}

/// Date-range filter options supported by `/api/qkaro/salon/billing`.
enum BillingDateRange {
  /// Only today's billing & reconciliations.
  today('today', 'Today'),

  /// Current week.
  week('week', 'This Week'),

  /// Current month.
  month('month', 'This Month'),

  /// All historical billing records.
  all('all', 'All Time');

  const BillingDateRange(this.apiValue, this.label);

  /// Backend `date_range` value.
  final String apiValue;

  /// UI chip label.
  final String label;
}

/// Summary totals returned inside `summary` by `/api/qkaro/salon/billing`.
class PartnerBillingSummary extends Equatable {
  /// Creates a [PartnerBillingSummary].
  const PartnerBillingSummary({
    required this.totalBillingPayment,
    required this.reconcilePendingPayment,
    required this.totalReconcile,
  });

  /// Total billed payment (`total_billing_payment`).
  final double totalBillingPayment;

  /// Number/amount pending reconciliation (`reconcile_pending_payment`).
  final double reconcilePendingPayment;

  /// Total reconciled payment (`total_reconcile`).
  final double totalReconcile;

  @override
  List<Object?> get props => <Object?>[
        totalBillingPayment,
        reconcilePendingPayment,
        totalReconcile,
      ];
}

/// Individual transaction row returned inside `billing_list`.
class PartnerBillingEntry extends Equatable {
  /// Creates a [PartnerBillingEntry].
  const PartnerBillingEntry({
    required this.id,
    required this.tokenNumber,
    required this.customerName,
    required this.amount,
    required this.paymentMethod,
    required this.status,
    required this.dateLabel,
  });

  /// Unique billing/payment ID.
  final String id;

  /// Associated queue token number.
  final String tokenNumber;

  /// Customer name.
  final String customerName;

  /// Paid amount in INR.
  final double amount;

  /// Payment method label (`UPI`, `Cash`, etc.).
  final String paymentMethod;

  /// Settlement/reconcile status.
  final String status;

  /// Display timestamp/date.
  final String dateLabel;

  @override
  List<Object?> get props => <Object?>[
        id,
        tokenNumber,
        customerName,
        amount,
        paymentMethod,
        status,
        dateLabel,
      ];
}

/// Complete billing summary + list response for the Partner Billing screen.
class PartnerBillingReport extends Equatable {
  /// Creates a [PartnerBillingReport].
  const PartnerBillingReport({
    required this.dateRange,
    required this.summary,
    required this.entries,
  });

  /// Active filter (`today`, `week`, `month`, `all`).
  final String dateRange;

  /// Aggregated payment totals.
  final PartnerBillingSummary summary;

  /// Itemized billing records (`billing_list`).
  final List<PartnerBillingEntry> entries;

  @override
  List<Object?> get props => <Object?>[dateRange, summary, entries];
}
