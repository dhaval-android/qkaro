import '../../core/error/app_exception.dart';
import '../../domain/models/customer_details.dart';
import '../../domain/models/live_queue_status.dart';
import '../../domain/models/partner_owner.dart';
import '../../domain/models/salon_service.dart';
import '../models/live_queue_dto.dart';
import '../models/partner_owner_dto.dart';
import '../models/salon_service_dto.dart';

/// Deterministic mock data source for the Salon Owner Partner Portal.
///
/// Used in unit/widget tests or when running with `--dart-define=USE_MOCK_PARTNER_DATA=true`.
class MockPartnerDataService {
  String _storedPassword = '';
  final Set<String> _registeredUserIds = <String>{
    'maruti@gmail.com',
    'existing_salon',
  };
  PartnerAccountDto _activeAccount = const PartnerAccountDto(
    ownerId: 101,
    profileId: 2,
    sequenceNo: 'QK-00002',
    salonName: 'Looks Unisex Salon & Spa',
    ownerName: 'Rajesh Patel',
    username: 'rajesh_salon',
    mobileNumber: '9898012345',
    address: 'A-203, New IOC Road, Orange Mall, Chandkheda',
    city: 'Ahmedabad',
    category: 'unisex',
    tagline: 'Welcome to Salon',
    aboutSalon: 'Unisex hair & beauty salon.',
    emergencyPhone: '+91 8200282067',
    weekdayHours: '09:00 AM - 08:00 PM',
    saturdayHours: '09:00 AM - 09:00 PM',
    sundayHours: '10:00 AM - 06:00 PM',
    advanceAmount: 10.0,
    taxAmount: 1.0,
    platformFee: 1.0,
    bankName: 'HDFC Bank',
    bankAccountNumber: '123456789012',
    ifscCode: 'HDFC0001234',
    authToken: 'demo_partner_token_v2',
  );

  int _nextServiceId = 5;
  final List<SalonServiceDto> _services = <SalonServiceDto>[
    const SalonServiceDto(
      id: '1',
      icon: 'fa-scissors',
      name: 'Classic Haircut & Styling',
      description: 'Precision haircut, scalp wash, and tailored blow-dry finish.',
      priceInr: 350.0,
      durationMinutes: 30,
      sequence: 10,
      isActive: true,
    ),
    const SalonServiceDto(
      id: '2',
      icon: 'fa-spa',
      name: 'Deep Conditioning Hair Spa',
      description: 'Nourishing botanical scalp massage with steam therapy.',
      priceInr: 650.0,
      durationMinutes: 45,
      sequence: 20,
      isActive: true,
    ),
    const SalonServiceDto(
      id: '3',
      icon: 'fa-user-md',
      name: 'Herbal Facial & Cleanup',
      description: 'Gentle exfoliation, de-tan mask, and hydrating glow serum.',
      priceInr: 899.0,
      durationMinutes: 50,
      sequence: 30,
      isActive: true,
    ),
    const SalonServiceDto(
      id: '4',
      icon: 'fa-medkit',
      name: 'Beard Trim & Grooming',
      description: 'Crisp razor edge shaping and soothing aftershave treatment.',
      priceInr: 250.0,
      durationMinutes: 20,
      sequence: 40,
      isActive: true,
    ),
  ];

  /// Simulates partner authentication.
  Future<PartnerAccountDto> login({
    required String usernameOrMobile,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (password.trim() == 'wrong_password' ||
        (_storedPassword.isNotEmpty && password != _storedPassword)) {
      throw const AuthException(
        'Login Or Password wrong : Access Denied',
        code: 'AUTH_FAILED',
      );
    }
    _storedPassword = password;
    return PartnerAccountDto(
      ownerId: _activeAccount.ownerId,
      profileId: _activeAccount.profileId,
      sequenceNo: _activeAccount.sequenceNo,
      salonName: _activeAccount.salonName,
      ownerName: _activeAccount.ownerName,
      username: usernameOrMobile.contains(RegExp(r'^\d+$'))
          ? _activeAccount.username
          : usernameOrMobile.trim(),
      mobileNumber: usernameOrMobile.contains(RegExp(r'^\d+$'))
          ? usernameOrMobile.trim()
          : _activeAccount.mobileNumber,
      address: _activeAccount.address,
      city: _activeAccount.city,
      category: _activeAccount.category,
      tagline: _activeAccount.tagline,
      aboutSalon: _activeAccount.aboutSalon,
      emergencyPhone: _activeAccount.emergencyPhone,
      weekdayHours: _activeAccount.weekdayHours,
      saturdayHours: _activeAccount.saturdayHours,
      sundayHours: _activeAccount.sundayHours,
      advanceAmount: _activeAccount.advanceAmount,
      taxAmount: _activeAccount.taxAmount,
      platformFee: _activeAccount.platformFee,
      bankName: _activeAccount.bankName,
      bankAccountNumber: _activeAccount.bankAccountNumber,
      ifscCode: _activeAccount.ifscCode,
      bannerImageBase64: _activeAccount.bannerImageBase64,
      authToken: _activeAccount.authToken,
      galleryImages: _activeAccount.galleryImages,
    );
  }

  /// Checks whether [username] (`salon_user_id`) is available in mock registry.
  Future<void> checkUsernameAvailable(String username) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final normalizedId = username.trim().toLowerCase();
    if (_registeredUserIds.contains(normalizedId)) {
      throw ValidationException(
        'User ID "${username.trim()}" is already registered. Please choose another User ID or log in.',
        code: 'DUPLICATE_USER_ID',
      );
    }
  }

  /// Simulates submitting salon onboarding details with User ID duplication check.
  Future<PartnerAccountDto> registerSalon(PartnerRegistrationRequest request) async {
    await checkUsernameAvailable(request.username);
    _registeredUserIds.add(request.username.trim().toLowerCase());
    _storedPassword = request.password;
    _activeAccount = PartnerAccountDto(
      ownerId: 102,
      profileId: 2,
      sequenceNo: 'QK-00002',
      salonName: request.salonName,
      ownerName: request.ownerName,
      username: request.username,
      mobileNumber: request.mobileNumber,
      address: request.address,
      city: request.city,
      category: request.category.apiValue,
      aboutSalon: request.aboutSalon,
      emergencyPhone: '+91 ${request.mobileNumber}',
      weekdayHours: request.weekdayHours,
      saturdayHours: request.saturdayHours,
      sundayHours: request.sundayHours,
      bankName: request.bankName,
      bankAccountNumber: request.bankAccountNumber,
      ifscCode: request.ifscCode,
      bannerImageBase64: request.bannerImageBase64,
      authToken: 'demo_partner_token_new',
      galleryImages: _activeAccount.galleryImages,
    );
    return _activeAccount;
  }

  /// Returns sample Partner Dashboard metrics.
  Future<PartnerDashboardStatsDto> getDashboardStats() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return const PartnerDashboardStatsDto(
      activeTokensCount: 6,
      servedTodayCount: 24,
      averageWaitMinutes: 12,
      currentServingToken: '004',
      activeStylistsCount: 4,
      todayRevenueInr: 4850.0,
    );
  }

  /// Returns the mutable list of mock partner services.
  Future<List<SalonServiceDto>> getServices() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return List<SalonServiceDto>.from(_services);
  }

  /// Creates and stores a new [SalonServiceDto].
  Future<SalonServiceDto> createService({
    required String name,
    required String description,
    required String iconKey,
    double price = 0.0,
    int approxTime = 30,
    int sequence = 10,
    bool isActive = true,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    final created = SalonServiceDto(
      id: '${_nextServiceId++}',
      icon: iconKey,
      name: name,
      description: description,
      priceInr: price,
      durationMinutes: approxTime,
      sequence: sequence,
      isActive: isActive,
    );
    _services.add(created);
    return created;
  }

  /// Updates an existing service matching `service.id`.
  Future<SalonServiceDto> updateService(SalonService service) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    final updated = SalonServiceDto(
      id: service.id,
      icon: service.iconKey,
      name: service.name,
      description: service.description,
      priceInr: service.priceInr,
      durationMinutes: service.durationMinutes,
      sequence: service.sequence,
      isActive: service.isActive,
    );
    final idx = _services.indexWhere((s) => s.id == service.id);
    if (idx >= 0) {
      _services[idx] = updated;
    }
    return updated;
  }

  /// Deletes the service matching [serviceId].
  Future<void> deleteService(String serviceId) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    _services.removeWhere((s) => s.id == serviceId);
  }

  /// Updates the persisted mock salon details.
  Future<PartnerAccountDto> updateSalonDetails(PartnerAccount account) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    _activeAccount = PartnerAccountDto.fromDomain(account);
    return _activeAccount;
  }

  /// Simulates changing the salon owner password.
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    if (_storedPassword.isNotEmpty && oldPassword != _storedPassword) {
      throw const ValidationException('Current password does not match.');
    }
    if (newPassword != confirmPassword) {
      throw const ValidationException('New passwords do not match.');
    }
    _storedPassword = newPassword;
  }

  /// Appends uploaded gallery images to the active mock salon account.
  Future<PartnerAccountDto> addGalleryImages(
    List<PartnerGalleryImage> images,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final merged = <PartnerGalleryImage>[
      ..._activeAccount.galleryImages,
      ...images,
    ];
    _activeAccount = PartnerAccountDto.fromDomain(
      _activeAccount.toDomain().copyWith(galleryImages: merged),
    );
    return _activeAccount;
  }

  final List<QueueEntryDto> _tokens = <QueueEntryDto>[
    const QueueEntryDto(
      queuId: 39,
      queuNumber: '001',
      name: 'Rahul Sharma',
      gender: 'male',
      status: 'running',
      phone: '9876543210',
      note: 'Haircut & Beard Trim',
      arrivalTime: '10:10 AM',
    ),
    const QueueEntryDto(
      queuId: 40,
      queuNumber: '002',
      name: 'Gopal Verma',
      gender: 'male',
      status: 'waiting',
      phone: '9898012345',
      note: 'Classic Haircut',
      arrivalTime: '10:25 AM',
    ),
    const QueueEntryDto(
      queuId: 41,
      queuNumber: '003',
      name: 'Priya Patel',
      gender: 'female',
      status: 'waiting',
      phone: '9712345678',
      note: 'Hair Spa & Blow-dry',
      arrivalTime: '10:35 AM',
    ),
    const QueueEntryDto(
      queuId: 38,
      queuNumber: '000',
      name: 'Shyam Desai',
      gender: 'male',
      status: 'visited',
      phone: '9925011223',
      arrivalTime: '09:40 AM',
    ),
  ];

  /// Returns deterministic mock billing metrics matching `/api/qkaro/salon/billing`.
  Future<PartnerBillingReportDto> getBilling({
    String dateRange = 'today',
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    return PartnerBillingReportDto(
      dateRange: dateRange,
      totalBillingPayment: dateRange == 'today' ? 1200.0 : 4850.0,
      reconcilePendingPayment: 120.0,
      totalReconcile: dateRange == 'today' ? 1080.0 : 4730.0,
      entries: const <PartnerBillingEntry>[
        PartnerBillingEntry(
          id: '101',
          tokenNumber: '001',
          customerName: 'Rahul Sharma',
          amount: 350.0,
          paymentMethod: 'UPI',
          status: 'reconciled',
          dateLabel: '10:15 AM',
        ),
        PartnerBillingEntry(
          id: '102',
          tokenNumber: '002',
          customerName: 'Priya Patel',
          amount: 850.0,
          paymentMethod: 'UPI',
          status: 'pending',
          dateLabel: '11:40 AM',
        ),
      ],
    );
  }

  /// Returns the mutable list of mock queue tokens for the partner salon.
  Future<List<QueueEntryDto>> getPartnerTokens() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return List<QueueEntryDto>.from(_tokens);
  }

  /// Updates the status (`waiting`, `running`, `visited`, `cancelled`) of [queuId].
  Future<QueueEntryDto> updateTokenStatus({
    required int queuId,
    required QueueTokenStatus status,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    final idx = _tokens.indexWhere((t) => t.queuId == queuId);
    if (idx < 0) {
      throw const NotFoundException('Token not found in queue.');
    }
    final current = _tokens[idx];
    final updated = QueueEntryDto(
      queuId: current.queuId,
      queuNumber: current.queuNumber,
      name: current.name,
      gender: current.gender,
      status: status.apiValue,
      phone: current.phone,
      age: current.age,
      note: current.note,
      arrivalTime: current.arrivalTime,
    );
    _tokens[idx] = updated;
    return updated;
  }

  /// Creates a walk-in token in the mock partner queue with empty services.
  Future<QueueEntryDto> createOwnerToken(CustomerDetails customer) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    final nextId = _tokens.isEmpty
        ? 50
        : _tokens.map((t) => t.queuId).reduce((a, b) => a > b ? a : b) + 1;
    final nextNumber = (_tokens.length + 1).toString().padLeft(3, '0');
    final entry = QueueEntryDto(
      queuId: nextId,
      queuNumber: nextNumber,
      name: customer.fullName,
      gender: customer.gender.apiValue,
      status: 'waiting',
      phone: customer.mobileNumber,
      age: customer.age,
      note: customer.note.trim(),
      arrivalTime: 'Just now',
    );
    _tokens.add(entry);
    return entry;
  }

  /// Simulates `/api/qkaro/salon/opne/close` in mock mode.
  Future<({bool isOpen, String message})> setSalonOpenClose({
    required bool isOpen,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    return (
      isOpen: isOpen,
      message: isOpen
          ? 'Salon is now Open for walk-in tokens.'
          : 'Salon has been marked Closed.',
    );
  }
}
