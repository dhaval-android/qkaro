import '../../domain/models/partner_owner.dart';

/// API Data Transfer Object for [PartnerAccount].
class PartnerAccountDto {
  /// Creates a [PartnerAccountDto].
  const PartnerAccountDto({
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
    this.emergencyPhone = '+91 8200282067',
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

  static String _readString(dynamic value) {
    if (value == null || value is bool) return '';
    return value.toString().trim();
  }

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

  /// Constructs a [PartnerAccountDto] from an existing [PartnerAccount].
  factory PartnerAccountDto.fromDomain(PartnerAccount account) {
    return PartnerAccountDto(
      ownerId: account.ownerId,
      profileId: account.profileId,
      sequenceNo: account.sequenceNo,
      salonName: account.salonName,
      ownerName: account.ownerName,
      username: account.username,
      mobileNumber: account.mobileNumber,
      address: account.address,
      city: account.city,
      category: account.category.apiValue,
      tagline: account.tagline,
      aboutSalon: account.aboutSalon,
      emergencyPhone: account.emergencyPhone,
      weekdayHours: account.weekdayHours,
      saturdayHours: account.saturdayHours,
      sundayHours: account.sundayHours,
      advanceAmount: account.advanceAmount,
      taxAmount: account.taxAmount,
      platformFee: account.platformFee,
      bankName: account.bankName,
      bankAccountNumber: account.bankAccountNumber,
      ifscCode: account.ifscCode,
      bannerImageBase64: account.bannerImageBase64,
      authToken: account.authToken,
      accountState: account.accountState,
      statusMessage: account.statusMessage,
      galleryImages: account.galleryImages,
      isOpen: account.isOpen,
      manualOpenOverride: account.manualOpenOverride,
      minimumDuration: account.minimumDuration,
    );
  }

  /// Parses a backend JSON partner/user response into a [PartnerAccountDto].
  ///
  /// Handles flat responses from `/api/user/token` as well as nested `partner_data`,
  /// `salon_data`, `user_data`, or `data` envelopes.
  factory PartnerAccountDto.fromJson(Map<String, dynamic> json) {
    final nested = json['partner_data'] ??
        json['salon_data'] ??
        json['user_data'] ??
        json['data'];
    final map = <String, dynamic>{
      if (nested is Map<String, dynamic>) ...nested,
      ...json,
    };

    final rawGallery = map['images'] ?? map['gallery_images'];
    final gallery = <PartnerGalleryImage>[
      if (rawGallery is List<dynamic>)
        for (final item in rawGallery.whereType<Map<String, dynamic>>())
          PartnerGalleryImage(
            name: (item['name'] ?? 'Salon Photo').toString(),
            imageBase64: (item['image'] ?? '').toString(),
          ),
    ];

    return PartnerAccountDto(
      ownerId: ((map['owner_id'] ?? map['uid'] ?? map['user_id']) as num?)
              ?.toInt() ??
          1,
      profileId: ((map['profile_id'] ?? map['salon_id']) as num?)?.toInt() ?? 1,
      sequenceNo: (map['sequence_no'] ?? map['reference no'] ?? '')
          .toString()
          .trim(),
      salonName:
          (map['salon_name'] ?? map['profile_name'] ?? map['name'] ?? 'QKaro Partner Salon')
              .toString()
              .trim(),
      ownerName: (map['owner_name'] ?? map['user_name'] ?? 'Salon Owner')
          .toString()
          .trim(),
      username:
          (map['salon_user_id'] ?? map['username'] ?? map['login'] ?? '')
              .toString()
              .trim(),
      mobileNumber: (map['mobile'] ?? map['mobile_number'] ?? map['phone'] ?? '')
          .toString()
          .trim(),
      address: _readString(map['address']),
      city: _readString(map['city'] ?? map['salon_city']),
      category: (map['category'] ?? 'unisex').toString().trim(),
      tagline: (map['welcome_tag'] ?? map['tagline'] ?? 'Welcome to Salon')
          .toString()
          .trim(),
      aboutSalon: (map['about_salon'] ?? '').toString().trim(),
      emergencyPhone:
          (map['emergency_phone'] ?? map['mobile'] ?? '+91 8200282067')
              .toString()
              .trim(),
      weekdayHours:
          (map['weekday_hours'] ?? '09:00 AM - 08:00 PM').toString().trim(),
      saturdayHours:
          (map['saturday_hours'] ?? '09:00 AM - 09:00 PM').toString().trim(),
      sundayHours:
          (map['sunday_hours'] ?? '10:00 AM - 06:00 PM').toString().trim(),
      advanceAmount: (map['advance_amount'] as num?)?.toDouble() ?? 10.0,
      taxAmount: (map['tax_amount'] as num?)?.toDouble() ?? 1.0,
      platformFee:
          ((map['Platform_fee'] ?? map['platform_fee']) as num?)?.toDouble() ??
              1.0,
      bankName: (map['bank_name'] ?? '').toString().trim(),
      bankAccountNumber: (map['bank_account_number'] ?? '').toString().trim(),
      ifscCode: (map['ifsc_code'] ?? '').toString().trim(),
      bannerImageBase64:
          (map['banner_image'] ?? map['mobile_baner_image'] ?? '')
              .toString()
              .trim(),
      authToken: (map['token'] ?? map['auth_token'] ?? map['access_token'] ?? '')
          .toString()
          .trim(),
      accountState: (map['state'] ?? 'active').toString().trim(),
      statusMessage: (map['message'] ?? '').toString().trim(),
      galleryImages: gallery,
      isOpen: _readOptionalBool(
            map['is_open'] ??
                map['open_close_status'] ??
                map['open_status'] ??
                map['is_salon_open'] ??
                map['salon_open'] ??
                map['open_close'] ??
                map['salon_status'],
          ) ??
          _readOptionalBool(map['status']),
      manualOpenOverride: map['manual_open_override'] == true,
      minimumDuration: (map['minimum_duration'] as num?)?.toInt() ??
          int.tryParse((map['minimum_duration'] ?? '').toString().trim()) ??
          0,
    );
  }

  /// Partner owner ID (`uid` / `owner_id`).
  final int ownerId;

  /// Linked salon profile ID (`profile_id`).
  final int profileId;

  /// Salon QR sequence code.
  final String sequenceNo;

  /// Salon display name (`name` / `salon_name`).
  final String salonName;

  /// Owner / manager name.
  final String ownerName;

  /// Login username (`salon_user_id` / `login`).
  final String username;

  /// Registered mobile number (`mobile` / `mobile_number`).
  final String mobileNumber;

  /// Physical salon address.
  final String address;

  /// City name of the salon (`city`).
  final String city;

  /// Category API key.
  final String category;

  /// Welcome tagline.
  final String tagline;

  /// Descriptive summary (`about_salon`).
  final String aboutSalon;

  /// Front-desk / emergency phone.
  final String emergencyPhone;

  /// Mon-Fri hours.
  final String weekdayHours;

  /// Saturday hours.
  final String saturdayHours;

  /// Sunday hours.
  final String sundayHours;

  /// Base advance amount.
  final double advanceAmount;

  /// Tax amount.
  final double taxAmount;

  /// Platform fee.
  final double platformFee;

  /// Settlement bank name (`bank_name`).
  final String bankName;

  /// Settlement bank account number (`bank_account_number`).
  final String bankAccountNumber;

  /// Bank IFSC code (`ifsc_code`).
  final String ifscCode;

  /// Base64 banner image.
  final String bannerImageBase64;

  /// Session auth token (`token`).
  final String authToken;

  /// Backend approval state (`active` / `waiting`).
  final String accountState;

  /// Server informational message on registration (`message`).
  final String statusMessage;

  /// Stored gallery images.
  final List<PartnerGalleryImage> galleryImages;

  /// Server `is_open` override flag when present.
  final bool? isOpen;

  /// Persisted flag indicating manual force-open override outside scheduled hours.
  final bool manualOpenOverride;

  /// Minimum fallback duration in minutes (`minimum_duration`).
  final int minimumDuration;

  /// Serializes this DTO into JSON for local persistence or API updates.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'owner_id': ownerId,
        'profile_id': profileId,
        'sequence_no': sequenceNo,
        'salon_name': salonName,
        'owner_name': ownerName,
        'username': username,
        'mobile_number': mobileNumber,
        'mobile': mobileNumber,
        'address': address,
        'city': city,
        'category': category,
        'welcome_tag': tagline,
        'about_salon': aboutSalon,
        'emergency_phone': emergencyPhone,
        'weekday_hours': weekdayHours,
        'saturday_hours': saturdayHours,
        'sunday_hours': sundayHours,
        'advance_amount': advanceAmount,
        'tax_amount': taxAmount,
        'Platform_fee': platformFee,
        'bank_name': bankName,
        'bank_account_number': bankAccountNumber,
        'ifsc_code': ifscCode,
        'banner_image': bannerImageBase64,
        'token': authToken,
        'auth_token': authToken,
        'state': accountState,
        'message': statusMessage,
        if (isOpen != null) 'is_open': isOpen,
        'manual_open_override': manualOpenOverride,
        'minimum_duration': minimumDuration,
        'gallery_images': galleryImages
            .map(
              (img) => <String, dynamic>{
                'name': img.name,
                'image': img.imageBase64,
              },
            )
            .toList(),
      };

  /// Converts this DTO into an immutable [PartnerAccount].
  PartnerAccount toDomain() => PartnerAccount(
        ownerId: ownerId,
        profileId: profileId,
        sequenceNo: sequenceNo,
        salonName: salonName,
        ownerName: ownerName,
        username: username,
        mobileNumber: mobileNumber,
        address: address,
        city: city,
        category: SalonCategoryType.fromApi(category),
        tagline: tagline,
        aboutSalon: aboutSalon,
        emergencyPhone: emergencyPhone,
        weekdayHours: weekdayHours,
        saturdayHours: saturdayHours,
        sundayHours: sundayHours,
        advanceAmount: advanceAmount,
        taxAmount: taxAmount,
        platformFee: platformFee,
        bankName: bankName,
        bankAccountNumber: bankAccountNumber,
        ifscCode: ifscCode,
        bannerImageBase64: bannerImageBase64,
        authToken: authToken,
        accountState: accountState,
        statusMessage: statusMessage,
        galleryImages: galleryImages,
        isOpen: isOpen,
        manualOpenOverride: manualOpenOverride,
        minimumDuration: minimumDuration,
      );
}

/// API Data Transfer Object for [PartnerDashboardStats].
class PartnerDashboardStatsDto {
  /// Creates a [PartnerDashboardStatsDto].
  const PartnerDashboardStatsDto({
    required this.activeTokensCount,
    required this.servedTodayCount,
    required this.averageWaitMinutes,
    required this.currentServingToken,
    required this.activeStylistsCount,
    required this.todayRevenueInr,
  });

  /// Parses backend JSON into [PartnerDashboardStatsDto].
  factory PartnerDashboardStatsDto.fromJson(Map<String, dynamic> json) {
    return PartnerDashboardStatsDto(
      activeTokensCount: (json['active_tokens_count'] as num?)?.toInt() ?? 0,
      servedTodayCount: (json['served_today_count'] as num?)?.toInt() ?? 0,
      averageWaitMinutes: (json['average_wait_minutes'] as num?)?.toInt() ?? 10,
      currentServingToken:
          (json['current_serving_token'] ?? '001').toString().trim(),
      activeStylistsCount: (json['active_stylists_count'] as num?)?.toInt() ?? 3,
      todayRevenueInr: (json['today_revenue_inr'] as num?)?.toDouble() ?? 0.0,
    );
  }

  /// Active waiting tokens count.
  final int activeTokensCount;

  /// Completed tokens today.
  final int servedTodayCount;

  /// Average wait minutes.
  final int averageWaitMinutes;

  /// Current token being served.
  final String currentServingToken;

  /// Active stylists count.
  final int activeStylistsCount;

  /// Total revenue today in INR.
  final double todayRevenueInr;

  /// Converts this DTO into an immutable [PartnerDashboardStats].
  PartnerDashboardStats toDomain() => PartnerDashboardStats(
        activeTokensCount: activeTokensCount,
        servedTodayCount: servedTodayCount,
        averageWaitMinutes: averageWaitMinutes,
        currentServingToken: currentServingToken,
        activeStylistsCount: activeStylistsCount,
        todayRevenueInr: todayRevenueInr,
      );
}

/// API Data Transfer Object for `/api/qkaro/salon/billing` responses.
class PartnerBillingReportDto {
  /// Creates a [PartnerBillingReportDto].
  const PartnerBillingReportDto({
    required this.dateRange,
    required this.totalBillingPayment,
    required this.reconcilePendingPayment,
    required this.totalReconcile,
    required this.entries,
  });

  /// Parses billing JSON response containing `date_range`, `summary`, and `billing_list`.
  factory PartnerBillingReportDto.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'] is Map<String, dynamic>
        ? json['summary'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final rawList = json['billing_list'];

    final entries = <PartnerBillingEntry>[
      if (rawList is List<dynamic>)
        for (final item in rawList.whereType<Map<String, dynamic>>())
          PartnerBillingEntry(
            id: (item['id'] ?? item['transaction_id'] ?? item['payment_id'] ?? '')
                .toString(),
            tokenNumber:
                (item['queu_number'] ?? item['token_number'] ?? '--')
                    .toString()
                    .trim(),
            customerName:
                (item['visitor_name'] ?? item['customer_name'] ?? item['name'] ?? 'Guest')
                    .toString()
                    .trim(),
            amount:
                ((item['amount'] ?? item['total_amount'] ?? item['total_paid_amount'])
                            as num?)
                        ?.toDouble() ??
                    0.0,
            paymentMethod:
                (item['payment_method'] ?? item['payment_method_name'] ?? 'UPI')
                    .toString()
                    .trim(),
            status:
                (item['reconcile_status'] ?? item['payment_status'] ?? item['status'] ?? 'paid')
                    .toString()
                    .trim(),
            dateLabel: (item['date'] ?? item['created_at'] ?? '').toString().trim(),
          ),
    ];

    return PartnerBillingReportDto(
      dateRange: (json['date_range'] ?? 'today').toString().trim(),
      totalBillingPayment:
          (summary['total_billing_payment'] as num?)?.toDouble() ?? 0.0,
      reconcilePendingPayment:
          (summary['reconcile_pending_payment'] as num?)?.toDouble() ?? 0.0,
      totalReconcile: (summary['total_reconcile'] as num?)?.toDouble() ?? 0.0,
      entries: entries,
    );
  }

  /// Filter echoed by the API (`today`, `week`, `month`, `all`).
  final String dateRange;

  /// Total billed payment (`total_billing_payment`).
  final double totalBillingPayment;

  /// Reconcile pending payment (`reconcile_pending_payment`).
  final double reconcilePendingPayment;

  /// Total reconciled payment (`total_reconcile`).
  final double totalReconcile;

  /// Parsed transactions.
  final List<PartnerBillingEntry> entries;

  /// Converts this DTO into an immutable [PartnerBillingReport].
  PartnerBillingReport toDomain() => PartnerBillingReport(
        dateRange: dateRange,
        summary: PartnerBillingSummary(
          totalBillingPayment: totalBillingPayment,
          reconcilePendingPayment: reconcilePendingPayment,
          totalReconcile: totalReconcile,
        ),
        entries: entries,
      );
}
