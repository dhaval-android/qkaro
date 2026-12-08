import 'package:equatable/equatable.dart';

/// Optional category classification when provided by a service item.
enum ServiceCategory {
  /// Displays every available service.
  all('all', 'All Services'),

  /// Haircuts, washes, coloring, and hair spa treatments.
  hair('hair', 'Hair & Spa'),

  /// Facials, skin cleanups, and de-tan treatments.
  skin('skin', 'Skin & Facial'),

  /// Beard styling, shaving, and grooming packages.
  grooming('grooming', 'Beard & Grooming');

  const ServiceCategory(this.id, this.label);

  /// Machine-readable category identifier.
  final String id;

  /// User-facing pill label.
  final String label;

  /// Resolves a [ServiceCategory] from a raw API [value], or returns `null`.
  static ServiceCategory? tryFromId(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    for (final category in ServiceCategory.values) {
      if (category.id.toLowerCase() == value.trim().toLowerCase()) {
        return category;
      }
    }
    return null;
  }
}

/// Domain model representing a single salon service from `/api/qkaro/salon/service`.
class SalonService extends Equatable {
  /// Creates an immutable [SalonService].
  const SalonService({
    required this.id,
    required this.name,
    required this.description,
    required this.iconKey,
    this.category,
    this.priceInr,
    this.durationMinutes,
    this.sequence,
    this.isActive = true,
    this.isPopular = false,
  });

  /// Unique numeric or string service identifier (`id` / `service_id`).
  final String id;

  /// Display title of the service (`name`).
  final String name;

  /// Detailed description (`description`).
  final String description;

  /// Icon token returned by API (`icon`, e.g., `fa-user-md` or `content_cut`).
  final String iconKey;

  /// Optional category when returned by the backend.
  final ServiceCategory? category;

  /// Optional price in INR (`price`).
  final double? priceInr;

  /// Optional estimated duration in minutes (`approx_time`).
  final int? durationMinutes;

  /// Display sort order (`sequence`).
  final int? sequence;

  /// Whether the service is currently active (`is_active`).
  final bool isActive;

  /// Whether the service displays the `Popular` highlight chip.
  final bool isPopular;

  @override
  List<Object?> get props => <Object?>[
        id,
        name,
        description,
        iconKey,
        category,
        priceInr,
        durationMinutes,
        sequence,
        isActive,
        isPopular,
      ];
}
