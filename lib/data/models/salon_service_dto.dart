import '../../domain/models/salon_service.dart';

/// API Data Transfer Object for items inside `service_data`.
class SalonServiceDto {
  /// Creates a [SalonServiceDto].
  const SalonServiceDto({
    required this.id,
    required this.icon,
    required this.name,
    required this.description,
    this.category,
    this.priceInr,
    this.durationMinutes,
    this.sequence,
    this.isActive = true,
    this.isPopular = false,
  });

  /// Parses a JSON item from `service_data` or service CRUD endpoints.
  factory SalonServiceDto.fromJson(Map<String, dynamic> json) {
    return SalonServiceDto(
      id: (json['service_id'] ?? json['id'] ?? '').toString(),
      icon: (json['icon'] ?? json['icon_key'] ?? 'fa-scissors').toString(),
      name: (json['name'] as String? ?? '').trim(),
      description: (json['description'] as String? ?? '').trim(),
      category: json['category'] as String?,
      priceInr: ((json['price'] ?? json['price_inr']) as num?)?.toDouble(),
      durationMinutes:
          ((json['approx_time'] ?? json['duration_minutes']) as num?)?.toInt(),
      sequence: (json['sequence'] as num?)?.toInt(),
      isActive: json['is_active'] as bool? ?? true,
      isPopular: json['is_popular'] as bool? ?? false,
    );
  }

  /// Service ID.
  final String id;

  /// FontAwesome or semantic icon key (`icon`).
  final String icon;

  /// Service title (`name`).
  final String name;

  /// Service description (`description`).
  final String description;

  /// Optional category identifier if provided.
  final String? category;

  /// Price in INR (`price`).
  final double? priceInr;

  /// Estimated duration in minutes (`approx_time`).
  final int? durationMinutes;

  /// Display sequence order (`sequence`).
  final int? sequence;

  /// Active status flag (`is_active`).
  final bool isActive;

  /// Popular badge flag.
  final bool isPopular;

  /// Serializes this DTO to JSON for offline service catalog persistence.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'icon': icon,
        'name': name,
        'description': description,
        if (category != null) 'category': category,
        if (priceInr != null) 'price': priceInr,
        if (durationMinutes != null) 'approx_time': durationMinutes,
        if (sequence != null) 'sequence': sequence,
        'is_active': isActive,
        'is_popular': isPopular,
      };

  /// Converts this DTO into a [SalonService] domain entity.
  SalonService toDomain() => SalonService(
        id: id,
        name: name,
        description: description,
        iconKey: icon,
        category: ServiceCategory.tryFromId(category),
        priceInr: priceInr,
        durationMinutes: durationMinutes,
        sequence: sequence,
        isActive: isActive,
        isPopular: isPopular,
      );
}
