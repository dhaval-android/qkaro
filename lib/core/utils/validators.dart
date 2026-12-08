/// Form and input validation functions used across QKaro customer and QR flows.
class Validators {
  Validators._();

  /// Validates a scanned QR payload or manually entered salon `profile_id` / `salon_user_id`.
  static String? salonCode(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter a salon User ID, Profile ID, or scan a QR code.';
    }
    final numericId = int.tryParse(trimmed);
    if (numericId != null && numericId > 0) {
      return null;
    }
    if (trimmed.length < 3) {
      return 'Salon ID must be at least 3 characters (or a valid numeric ID).';
    }
    return null;
  }

  /// Validates the customer's full name.
  static String? fullName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter your full name.';
    }
    if (trimmed.length < 2) {
      return 'Name must be at least 2 characters.';
    }
    return null;
  }

  /// Validates a 10-digit mobile number (ignoring spaces).
  static String? mobileNumber(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\s+'), '');
    if (digits.isEmpty) {
      return 'Please enter your mobile number.';
    }
    if (!RegExp(r'^\d{10}$').hasMatch(digits)) {
      return 'Enter a valid 10-digit mobile number.';
    }
    return null;
  }

  /// Validates the customer's exact age between 1 and 110 years.
  static String? age(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter age.';
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed < 1 || parsed > 110) {
      return 'Enter a valid age between 1 and 110.';
    }
    return null;
  }

  /// Validates a partner's login username or mobile number.
  static String? usernameOrMobile(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter your username or mobile number.';
    }
    if (trimmed.length < 3) {
      return 'Must be at least 3 characters.';
    }
    return null;
  }

  /// Checks whether [username] is between 3 and 30 characters long.
  static bool hasValidUsernameLength(String username) =>
      username.length >= 3 && username.length <= 30;

  /// Checks whether [username] contains no whitespace anywhere.
  static bool hasNoWhitespace(String username) =>
      username.isNotEmpty && !RegExp(r'\s').hasMatch(username);

  /// Checks whether [username] starts with a letter and uses only letters,
  /// digits, underscores (`_`), or dots (`.`).
  static bool hasValidUsernameFormat(String username) =>
      RegExp(r'^[a-zA-Z][a-zA-Z0-9_.]*$').hasMatch(username);

  /// Validates a partner registration username (`rajesh_salon`).
  static String? username(String? value) {
    final raw = value ?? '';
    if (raw.isEmpty) {
      return 'Please enter a username.';
    }
    if (!hasNoWhitespace(raw)) {
      return 'Username cannot contain spaces or whitespace.';
    }
    if (!hasValidUsernameLength(raw)) {
      return 'Username must be 3 to 30 characters.';
    }
    if (!hasValidUsernameFormat(raw)) {
      return 'Start with a letter; use only letters, numbers, _ or .';
    }
    return null;
  }

  /// Checks whether [password] meets the 8-character minimum length rule.
  static bool hasMinPasswordLength(String password) => password.length >= 8;

  /// Checks whether [password] contains at least one uppercase letter and one digit.
  static bool hasUppercaseAndNumber(String password) =>
      RegExp(r'[A-Z]').hasMatch(password) && RegExp(r'\d').hasMatch(password);

  /// Checks whether [password] contains at least one special character.
  static bool hasSpecialCharacter(String password) =>
      RegExp(r'[!@#\$%^&*(),.?":{}|<>_\-+=\[\]\\\/~`]').hasMatch(password);

  /// Validates a partner password against all complexity rules.
  static String? strongPassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) {
      return 'Please create a password.';
    }
    if (!hasMinPasswordLength(password)) {
      return 'Password must be at least 8 characters.';
    }
    if (!hasUppercaseAndNumber(password)) {
      return 'Include at least 1 uppercase letter and 1 number.';
    }
    if (!hasSpecialCharacter(password)) {
      return 'Include at least 1 special character.';
    }
    return null;
  }

  /// Validates that [value] matches [originalPassword].
  static String? confirmPassword(String? value, String originalPassword) {
    if ((value ?? '').isEmpty) {
      return 'Please confirm your password.';
    }
    if (value != originalPassword) {
      return 'Passwords do not match.';
    }
    return null;
  }

  /// Validates a non-empty salon physical address.
  static String? salonAddress(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter your salon physical address.';
    }
    if (trimmed.length < 8) {
      return 'Please enter a complete street/area address.';
    }
    return null;
  }

  /// Validates a non-empty salon city name.
  static String? city(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter your salon city.';
    }
    if (trimmed.length < 2) {
      return 'City name must be at least 2 characters.';
    }
    return null;
  }

  /// Validates a 6-digit OTP code.
  static String? otpCode(String? value) {
    final digits = (value ?? '').trim();
    if (digits.length != 6 || !RegExp(r'^\d{6}$').hasMatch(digits)) {
      return 'Please enter the 6-digit verification code.';
    }
    return null;
  }
}
