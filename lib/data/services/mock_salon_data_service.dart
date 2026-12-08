import '../../domain/models/customer_details.dart';
import '../../domain/models/salon.dart';
import '../../domain/models/salon_service.dart';
import '../../domain/models/token_booking.dart';
import '../models/live_queue_dto.dart';
import '../models/salon_dto.dart';
import '../models/salon_service_dto.dart';
import '../models/token_booking_dto.dart';

/// Deterministic mock data source mirroring exact QKaro JSON-RPC payloads.
///
/// Used in unit/widget tests or when running with `--dart-define=USE_MOCK_DATA=true`.
class MockSalonDataService {
  int _nextQueueId = 38;
  final List<QueueEntryDto> _entries = <QueueEntryDto>[
    const QueueEntryDto(
      queuId: 33,
      queuNumber: '001',
      name: 'gopal',
      gender: 'male',
      status: 'running',
      approxTimeMinutes: 20,
    ),
    const QueueEntryDto(
      queuId: 35,
      queuNumber: '002',
      name: 'shaym',
      gender: 'male',
      status: 'waiting',
      approxTimeMinutes: 15,
    ),
    const QueueEntryDto(
      queuId: 36,
      queuNumber: '003',
      name: 'rahul',
      gender: 'male',
      status: 'waiting',
      approxTimeMinutes: 10,
    ),
  ];

  static const List<Map<String, dynamic>> _mockSearchProfiles =
      <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 2,
      'profile_id': 2,
      'name': 'Maruti Salon',
      'welcome_tag': 'Welcome to Salon',
      'sequence_no': 'QK-00002',
      'salon_user_id': 'maruti@gmail.com',
      'city': 'Ahmedabad',
    },
    <String, dynamic>{
      'id': 9,
      'profile_id': 9,
      'name': 'Rejar Salon',
      'welcome_tag': 'Welcome to Rejar Salon',
      'sequence_no': 'QK-00009',
      'salon_user_id': 'rajar_salon',
      'city': 'Surat',
    },
    <String, dynamic>{
      'id': 14,
      'profile_id': 14,
      'name': 'QKaro Luxury Salon',
      'welcome_tag': 'Unisex Hair & Beauty Studio',
      'sequence_no': 'QK-00014',
      'salon_user_id': 'rahul_salon',
      'city': 'Ahmedabad',
    },
  ];

  /// Searches mock salons by ID, salon user ID, name, or city with pagination.
  Future<List<SalonSearchProfileDto>> searchSalons(
    String query, {
    int page = 1,
    int limit = 10,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    final q = query.trim().toLowerCase();
    final matches = _mockSearchProfiles.where((entry) {
      if (q.isEmpty) return true;
      final name = (entry['name'] ?? '').toString().toLowerCase();
      final userId = (entry['salon_user_id'] ?? '').toString().toLowerCase();
      final seq = (entry['sequence_no'] ?? '').toString().toLowerCase();
      final city = (entry['city'] ?? '').toString().toLowerCase();
      final id = (entry['profile_id'] ?? '').toString().toLowerCase();
      return name.contains(q) ||
          userId.contains(q) ||
          seq.contains(q) ||
          city.contains(q) ||
          id == q;
    }).toList();

    final start = (page - 1) * limit;
    if (start >= matches.length || start < 0) {
      return const <SalonSearchProfileDto>[];
    }
    return matches
        .skip(start)
        .take(limit)
        .map(SalonSearchProfileDto.fromJson)
        .toList();
  }

  /// Returns a mock [SalonDto] matching [identifier] (`QK-00002`, `2`, `maruti@gmail.com`, etc.).
  Future<SalonDto?> findSalonAbout(String identifier) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final normalized = identifier.trim().toUpperCase();
    if (normalized == 'QK-00002' ||
        normalized == 'QK-00001' ||
        normalized == 'MARUTI01' ||
        normalized == 'THUS01' ||
        normalized == '#7829' ||
        normalized == '2' ||
        normalized == 'MARUTI@GMAIL.COM') {
      return SalonDto.fromJson(<String, dynamic>{
        'profile_id': 2,
        'salon_user_id': 'maruti@gmail.com',
        'mobile_baner_image': '',
        'name': 'Maruti Salon',
        'reference no': normalized.startsWith('QK-') ? normalized : 'QK-00002',
        'welcome_tag': 'Welcome to Salon',
        'experince': '5',
        'Performance': '99% Satisfaction',
        'emergency_phone': '+91 8200282067',
        'address': 'A- 203 , new ioc road , orange mall , chankheda',
        'city': 'Ahmedabad',
        'weekday_hours': '10:00 AM - 10:00 PM',
        'saturday_hours': '10:00 AM - 10:00 PM',
        'sunday_hours': '10:00 AM - 10:00 PM',
        'advance_amount': 10.0,
        'tax_amount': 1.0,
        'Platform_fee': 1.0,
        'total_amount': 12.0,
      });
    }
    return null;
  }

  /// Returns mock [SalonServiceDto] items mirroring `service_data`.
  Future<List<SalonServiceDto>> getServices() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return <SalonServiceDto>[
      const SalonServiceDto(
        id: '1',
        icon: 'fa-scissors',
        name: 'Classic Haircut & Styling',
        description:
            'Precision haircut, scalp wash, and tailored blow-dry finish.',
      ),
      const SalonServiceDto(
        id: '2',
        icon: 'fa-spa',
        name: 'Deep Conditioning Hair Spa',
        description:
            'Nourishing botanical scalp massage with steam therapy.',
      ),
      const SalonServiceDto(
        id: '3',
        icon: 'fa-user-md',
        name: 'Herbal Facial & Cleanup',
        description:
            'Gentle exfoliation, de-tan mask, and hydrating glow serum.',
      ),
      const SalonServiceDto(
        id: '4',
        icon: 'fa-medkit',
        name: 'Beard Trim & Grooming',
        description:
            'Crisp razor edge shaping and soothing aftershave treatment.',
      ),
    ];
  }

  /// Simulates `/api/qkaro/salon/book_token/with/payment` and appends to mock queue.
  Future<TokenBookingDto> createMockToken({
    required Salon salon,
    required CustomerDetails customer,
    List<SalonService> selectedServices = const <SalonService>[],
    required String razorpayPaymentId,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final queuId = _nextQueueId++;
    final queuNumber = '00${_entries.length + 1}';
    final durationMinutes = computeBookingTotalDuration(
      selectedServices,
      minimumDuration: salon.minimumDuration,
    );

    _entries.add(
      QueueEntryDto(
        queuId: queuId,
        queuNumber: queuNumber,
        name: customer.fullName,
        gender: customer.gender.apiValue,
        status: 'waiting',
        approxTimeMinutes: durationMinutes > 0 ? durationMinutes : 20,
      ),
    );

    return TokenBookingDto.fromJson(
      <String, dynamic>{
        'profile_id': salon.profileId,
        'profile_name': salon.name,
        'queu_id': queuId,
        'queu_number': queuNumber,
        'visitor_name': customer.fullName,
        'contact': customer.mobileNumber,
        'age': customer.age,
        'gender': customer.gender.apiValue,
        'date': '09:35 AM',
        'expected_duration': '~20 mins',
        'location': salon.address,
        'emergency_contact': salon.emergencyPhone,
        'payment_status': 'paid',
        'total_paid_amount': salon.totalAmount,
        'razorpay_order_id': 'order_mock_$queuId',
        'transaction_id': 27,
        'payment_id': 10,
      },
      fallbackSalonName: salon.name,
      fallbackSalonTagline: salon.tagline,
      fallbackPaymentRef: razorpayPaymentId,
    );
  }

  /// Simulates `/api/qkaro/salon/book_token/payment_status` in mock mode.
  Future<({TokenBookingDto dto, String message})> updateMockPaymentStatus({
    required TokenBooking booking,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String status,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final normalized = status.toLowerCase().trim();
    final dto = TokenBookingDto(
      profileId: booking.profileId,
      profileName: booking.profileName,
      queuId: booking.queuId,
      queuNumber: booking.queuNumber,
      visitorName: booking.customer.fullName,
      contact: booking.customer.mobileNumber,
      age: booking.customer.age,
      gender: booking.customer.gender.apiValue,
      dateDisplay: booking.bookedDateDisplay,
      location: booking.salonLocation,
      emergencyContact: booking.emergencyContact,
      paymentStatus: normalized == 'success' ? 'paid' : 'failed',
      totalPaidAmount: booking.totalPaidAmount,
      razorpayPaymentId: razorpayPaymentId.trim().isNotEmpty
          ? razorpayPaymentId.trim()
          : booking.paymentReference,
      razorpayOrderId: razorpayOrderId.trim().isNotEmpty
          ? razorpayOrderId.trim()
          : booking.razorpayOrderId,
      expectedDuration: booking.expectedDuration,
      transactionId: booking.transactionId,
      paymentId: booking.paymentId,
      salonName: booking.salonName,
      salonTagline: booking.salonTagline,
    );
    return (
      dto: dto,
      message: normalized == 'success'
          ? 'Payment confirmed successfully.'
          : 'Payment marked as failed.',
    );
  }

  /// Returns mock `live_status_data` entries.
  Future<List<QueueEntryDto>> getLiveStatusEntries() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return List<QueueEntryDto>.from(_entries);
  }
}
