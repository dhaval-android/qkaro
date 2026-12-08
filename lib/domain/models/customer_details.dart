import 'package:equatable/equatable.dart';

/// Customer gender options used by the salon for stylist allocation.
enum Gender {
  /// Male customer.
  male('male', 'Male'),

  /// Female customer.
  female('female', 'Female'),

  /// Non-binary or unspecified customer.
  other('other', 'Other');

  const Gender(this.apiValue, this.label);

  /// Serialized value expected by the backend API.
  final String apiValue;

  /// Human-readable pill label.
  final String label;
}

/// Immutable payload capturing customer input on the booking form screen.
class CustomerDetails extends Equatable {
  /// Creates a [CustomerDetails] object.
  const CustomerDetails({
    required this.fullName,
    required this.mobileNumber,
    required this.gender,
    required this.age,
    this.note = '',
  });

  /// Customer's full name.
  final String fullName;

  /// 10-digit mobile number (without country prefix).
  final String mobileNumber;

  /// Selected gender for stylist matching.
  final Gender gender;

  /// Customer age in years.
  final int age;

  /// Optional customer note or selected services summary (`note`).
  final String note;

  @override
  List<Object?> get props => <Object?>[
        fullName,
        mobileNumber,
        gender,
        age,
        note,
      ];
}
