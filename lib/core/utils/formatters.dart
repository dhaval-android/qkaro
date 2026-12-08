import 'dart:convert';

import 'package:intl/intl.dart';

/// Parsed salon lookup components extracted from a scanned QR or manual entry.
typedef ParsedSalonQr = ({
  int? profileId,
  String salonUserId,
  String sequenceNo,
  String name,
});

/// Real-time open/closing state computed from a salon's daily hours string.
enum SalonOpenStatus {
  /// Salon is currently open with more than 45 minutes left before closing.
  open('Open'),

  /// Salon is currently open and closes within the next 45 minutes.
  closingSoon('Closing soon'),

  /// Salon is closed today or outside operating hours.
  alreadyClosed('Already Closed');

  const SalonOpenStatus(this.label);

  /// User-facing status label rendered on Home & About cards.
  final String label;
}

/// Display formatting and QR payload parsing helpers across the QKaro app.
class Formatters {
  Formatters._();

  /// Formats an INR [amount] with two decimal places when [showDecimals] is `true`
  /// (e.g., `₹10.00`), or compact whole rupees otherwise (e.g., `₹12`).
  static String inr(double amount, {bool showDecimals = false}) {
    final format = showDecimals
        ? NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2)
        : NumberFormat.currency(
            locale: 'en_IN',
            symbol: '₹',
            decimalDigits: amount % 1 == 0 ? 0 : 2,
          );
    return format.format(amount);
  }

  /// Formats a duration in [minutes] as a readable string (e.g., `30 mins`, `1h 15m`).
  static String durationMinutes(int minutes) {
    if (minutes < 60) {
      return '$minutes mins';
    }
    final hours = minutes ~/ 60;
    final rem = minutes % 60;
    if (rem == 0) {
      return hours == 1 ? '1 hr' : '$hours hrs';
    }
    return '${hours}h ${rem}m';
  }

  /// Formats [address] with an optional [city] suffix without duplicating it.
  static String addressWithCity(String address, String city) {
    final trimmedAddress = address.trim();
    final trimmedCity = city.trim();
    if (trimmedAddress.isEmpty) return trimmedCity;
    if (trimmedCity.isEmpty ||
        trimmedAddress.toLowerCase().contains(trimmedCity.toLowerCase())) {
      return trimmedAddress;
    }
    return '$trimmedAddress, $trimmedCity';
  }

  /// Evaluates whether a salon with [hoursRange] (e.g. `09:00 AM - 08:00 PM` or
  /// `Closed`) is [SalonOpenStatus.open], [SalonOpenStatus.closingSoon], or
  /// [SalonOpenStatus.alreadyClosed] at [now] (defaults to local current time).
  static SalonOpenStatus evaluateSalonOpenStatus(
    String hoursRange, {
    DateTime? now,
  }) {
    final trimmed = hoursRange.trim();
    if (trimmed.isEmpty || trimmed.toLowerCase() == 'closed') {
      return SalonOpenStatus.alreadyClosed;
    }
    if (trimmed.toLowerCase().contains('24')) {
      return SalonOpenStatus.open;
    }

    final parts = trimmed.split('-');
    if (parts.length != 2) {
      return SalonOpenStatus.open;
    }

    final startMinutes = _parseTimeMinutes(parts[0].trim());
    final endMinutes = _parseTimeMinutes(parts[1].trim());
    if (startMinutes == null || endMinutes == null) {
      return SalonOpenStatus.open;
    }

    final current = now ?? DateTime.now();
    final nowMinutes = current.hour * 60 + current.minute;

    final int remainingMinutes;
    if (endMinutes > startMinutes) {
      if (nowMinutes < startMinutes || nowMinutes >= endMinutes) {
        return SalonOpenStatus.alreadyClosed;
      }
      remainingMinutes = endMinutes - nowMinutes;
    } else if (endMinutes < startMinutes) {
      // Overnight hours (e.g., 10:00 AM - 02:00 AM).
      if (nowMinutes >= startMinutes) {
        remainingMinutes = (24 * 60 - nowMinutes) + endMinutes;
      } else if (nowMinutes < endMinutes) {
        remainingMinutes = endMinutes - nowMinutes;
      } else {
        return SalonOpenStatus.alreadyClosed;
      }
    } else {
      return SalonOpenStatus.open;
    }

    if (remainingMinutes <= 45) {
      return SalonOpenStatus.closingSoon;
    }
    return SalonOpenStatus.open;
  }

  static int? _parseTimeMinutes(String rawTime) {
    final match = RegExp(
      r'^(\d{1,2}):(\d{2})\s*(AM|PM)?$',
      caseSensitive: false,
    ).firstMatch(rawTime.trim());
    if (match == null) return null;

    var hour = int.tryParse(match.group(1)!);
    final minute = int.tryParse(match.group(2)!);
    final period = match.group(3)?.toUpperCase();
    if (hour == null || minute == null || minute < 0 || minute > 59) {
      return null;
    }
    if (period != null) {
      if (hour < 1 || hour > 12) return null;
      if (period == 'AM') {
        if (hour == 12) hour = 0;
      } else if (period == 'PM') {
        if (hour != 12) hour += 12;
      }
    } else if (hour < 0 || hour > 23) {
      return null;
    }
    return hour * 60 + minute;
  }

  /// Formats a [DateTime] into 12-hour clock time (e.g., `09:35 AM`).
  static String time12Hour(DateTime dateTime) {
    return DateFormat('hh:mm a').format(dateTime);
  }

  /// Converts a 1-based queue [position] into an uppercase ordinal badge
  /// (e.g., `1` -> `1ST IN LINE`, `3` -> `3RD IN LINE`).
  static String ordinalInLine(int position) {
    if (position <= 0) return 'RUNNING';
    final mod100 = position % 100;
    final suffix = switch (position % 10) {
      1 when mod100 != 11 => 'ST',
      2 when mod100 != 12 => 'ND',
      3 when mod100 != 13 => 'RD',
      _ => 'TH',
    };
    return '$position$suffix IN LINE';
  }

  /// Builds the canonical JSON payload embedded inside a salon's counter QR code
  /// so customer scans resolve `profile_id` and `salon_user_id`.
  static String buildSalonQrPayload({
    required int profileId,
    required String salonUserId,
    required String salonName,
  }) {
    return jsonEncode(<String, dynamic>{
      if (profileId > 0) 'profile_id': profileId,
      if (salonUserId.trim().isNotEmpty) 'salon_user_id': salonUserId.trim(),
      if (salonName.trim().isNotEmpty) 'name': salonName.trim(),
    });
  }

  /// Parses a raw QR code string or manual input into `profileId`, `salonUserId`,
  /// `sequenceNo`, and `name`.
  ///
  /// Supports:
  /// - JSON payloads: `{"profile_id": 7, "salon_user_id": "maruti@gmail.com", "name": "Maruti Salon"}`
  ///   or `{"sequence_no": "QK-00002", "name": "Luv - 2"}`
  /// - URLs with query parameters or trailing path segments:
  ///   `https://qkaro.in/salon?profile_id=7&salon_user_id=maruti@gmail.com`
  /// - Numeric `profile_id` (`7`), email/user ID (`maruti@gmail.com`), or legacy code (`QK-00002`)
  static ParsedSalonQr parseQrPayload(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return (profileId: null, salonUserId: '', sequenceNo: '', name: '');
    }

    // 1. Try JSON payload encoded inside QR.
    if (trimmed.startsWith('{')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map<String, dynamic>) {
          final rawPid = decoded['profile_id'];
          final pid = rawPid is num
              ? rawPid.toInt()
              : int.tryParse(rawPid?.toString().trim() ?? '');
          final userId = (decoded['salon_user_id'] ?? '').toString().trim();
          final seq = (decoded['sequence_no'] ?? decoded['reference no'] ?? '')
              .toString()
              .trim()
              .toUpperCase();
          final name = (decoded['name'] ?? '').toString().trim();
          if ((pid != null && pid > 0) ||
              userId.isNotEmpty ||
              seq.isNotEmpty) {
            return (
              profileId: pid,
              salonUserId: userId,
              sequenceNo: seq,
              name: name,
            );
          }
        }
      } catch (_) {
        // Fall through to URL/plain-code parsing when not valid JSON.
      }
    }

    // 2. Try URI with query parameters or trailing path segment.
    final uri = Uri.tryParse(trimmed);
    if (uri != null &&
        (uri.scheme == 'http' ||
            uri.scheme == 'https' ||
            uri.queryParameters.isNotEmpty)) {
      final pid = int.tryParse(
        (uri.queryParameters['profile_id'] ?? '').trim(),
      );
      final userId = (uri.queryParameters['salon_user_id'] ?? '').trim();
      final querySeq =
          (uri.queryParameters['sequence_no'] ?? uri.queryParameters['code'] ?? '')
              .trim()
              .toUpperCase();
      final queryName = (uri.queryParameters['name'] ?? '').trim();
      if ((pid != null && pid > 0) ||
          userId.isNotEmpty ||
          querySeq.isNotEmpty) {
        return (
          profileId: pid,
          salonUserId: userId,
          sequenceNo: querySeq,
          name: queryName,
        );
      }
      if (uri.pathSegments.isNotEmpty) {
        final last = uri.pathSegments.last.trim();
        final pathPid = int.tryParse(last);
        if (pathPid != null && pathPid > 0) {
          return (
            profileId: pathPid,
            salonUserId: '',
            sequenceNo: '',
            name: queryName,
          );
        }
        return (
          profileId: null,
          salonUserId: last.contains('@') ? last : '',
          sequenceNo: last.contains('@') ? '' : last.toUpperCase(),
          name: queryName,
        );
      }
    }

    // 3. Plain numeric profile_id (e.g., "7" or "14").
    final numericId = int.tryParse(trimmed);
    if (numericId != null && numericId > 0) {
      return (
        profileId: numericId,
        salonUserId: '',
        sequenceNo: '',
        name: '',
      );
    }

    // 4. Plain email/user ID vs legacy QK-... sequence code.
    final isLegacySequence = RegExp(
          r'^(QK-\d+|MARUTI\d+|THUS\d+|#\d+)$',
          caseSensitive: false,
        ).hasMatch(trimmed);
    if (isLegacySequence) {
      return (
        profileId: null,
        salonUserId: '',
        sequenceNo: trimmed.toUpperCase(),
        name: '',
      );
    }

    return (
      profileId: null,
      salonUserId: trimmed,
      sequenceNo: trimmed.contains('@') ? '' : trimmed.toUpperCase(),
      name: '',
    );
  }

  /// Normalizes a raw scanned QR payload or manual code into a clean lookup string.
  static String normalizeSalonCode(String rawInput) {
    final parsed = parseQrPayload(rawInput);
    if (parsed.sequenceNo.isNotEmpty) return parsed.sequenceNo;
    if (parsed.salonUserId.isNotEmpty) return parsed.salonUserId;
    if (parsed.profileId != null) return parsed.profileId.toString();
    return '';
  }
}
