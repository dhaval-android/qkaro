import '../../domain/models/live_queue_status.dart';
import '../../domain/models/salon.dart';
import '../../domain/models/token_booking.dart';

/// API Data Transfer Object for an entry inside `live_status_data`.
class QueueEntryDto {
  /// Creates a [QueueEntryDto].
  const QueueEntryDto({
    required this.queuId,
    required this.queuNumber,
    required this.name,
    required this.gender,
    required this.status,
    this.approxTimeMinutes,
    this.phone = '',
    this.age,
    this.note = '',
    this.arrivalTime = '',
  });

  static String _readString(dynamic value) {
    if (value == null || value is bool) return '';
    return value.toString().trim();
  }

  static int? _readOptionalInt(dynamic value) {
    if (value == null || value is bool) return null;
    if (value is num) {
      final parsed = value.toInt();
      return parsed >= 0 ? parsed : null;
    }
    final parsed = int.tryParse(value.toString().trim());
    return (parsed != null && parsed >= 0) ? parsed : null;
  }

  /// Parses a JSON item from `live_status_data` into a [QueueEntryDto].
  factory QueueEntryDto.fromJson(Map<String, dynamic> json) {
    final parsedPhone = _readString(json['phone'] ?? json['contact']);
    final parsedNote = _readString(json['note']);
    final parsedArrival = _readString(json['arrival_time'] ?? json['date']);
    final parsedApproxTime = _readOptionalInt(
      json['approx_time'] ??
          json['total_duration'] ??
          json['duration'] ??
          json['approx_duration'],
    );
    return QueueEntryDto(
      queuId: _readOptionalInt(
            json['queu_id'] ??
                json['que_id'] ??
                json['queue_id'] ??
                json['id'],
          ) ??
          0,
      queuNumber: _readString(
        json['queu_number'] ??
            json['token_number'] ??
            json['queue_number'] ??
            json['que_number'],
      ),
      name: _readString(json['name'] ?? json['visitor_name']).isEmpty
          ? 'Walk-in Guest'
          : _readString(json['name'] ?? json['visitor_name']),
      gender: _readString(json['gender']),
      status: _readString(json['status']).isEmpty
          ? 'waiting'
          : _readString(json['status']),
      approxTimeMinutes: parsedApproxTime,
      phone: parsedPhone,
      age: _readOptionalInt(json['age']),
      note: parsedNote,
      arrivalTime: parsedArrival,
    );
  }

  /// Queue row ID (`queu_id`).
  final int queuId;

  /// Display token number (`queu_number`).
  final String queuNumber;

  /// Visitor name (`name`).
  final String name;

  /// Visitor gender (`gender`).
  final String gender;

  /// Backend status string (`status`).
  final String status;

  /// Optional per-token approximate duration in minutes (`approx_time`).
  final int? approxTimeMinutes;

  /// Optional customer phone number.
  final String phone;

  /// Optional customer age.
  final int? age;

  /// Optional visit note / service detail.
  final String note;

  /// Optional arrival time string.
  final String arrivalTime;

  /// Maps this DTO to a [QueueEntry] domain entity at 0-based [index].
  QueueEntry toDomain({
    required int index,
    required bool isCurrentUser,
    required int estimatedMinutesPerClient,
    int? estimatedWaitMinutes,
    bool isNextWaiting = false,
  }) {
    final tokenStatus = QueueTokenStatus.fromApi(status);
    final stage = QueueEntryStage.fromApi(
      status,
      index: index,
      isNextWaiting: isNextWaiting,
    );
    return QueueEntry(
      queuId: queuId,
      queuNumber: queuNumber,
      visitorName: name,
      gender: gender,
      rawStatus: status,
      tokenStatus: tokenStatus,
      orderIndex: index + 1,
      stage: stage,
      estimatedMinutes:
          estimatedWaitMinutes ?? ((index + 1) * estimatedMinutesPerClient),
      approxTimeMinutes: approxTimeMinutes,
      phone: phone,
      age: age,
      note: note,
      arrivalTime: arrivalTime,
      isCurrentUser: isCurrentUser,
    );
  }
}

/// Maps a list of [QueueEntryDto] items into a complete [LiveQueueStatus] snapshot.
class LiveQueueMapper {
  LiveQueueMapper._();

  static String _normalizeTokenNumber(String raw) {
    final cleaned = raw.trim().toLowerCase();
    return cleaned.startsWith('#') ? cleaned.substring(1).trim() : cleaned;
  }

  /// Builds a [LiveQueueStatus] from `live_status_data`, summing per-token
  /// `approx_time` values ahead of each token to estimate turn wait times.
  static LiveQueueStatus fromDtoList({
    required List<QueueEntryDto> rawEntries,
    required Salon salon,
    TokenBooking? activeBooking,
  }) {
    final fallbackMinutes = salon.minimumDuration > 0 ? salon.minimumDuration : 5;
    final positiveApprox = rawEntries
        .map((dto) => dto.approxTimeMinutes)
        .whereType<int>()
        .where((m) => m > 0)
        .toList();
    final avgMinutes = positiveApprox.isNotEmpty
        ? (positiveApprox.reduce((a, b) => a + b) / positiveApprox.length)
            .round()
            .clamp(1, 999)
        : fallbackMinutes;

    final activeQueuId = activeBooking?.queuId ?? 0;
    final isSameSalon = activeBooking != null &&
        (activeBooking.profileId <= 0 ||
            salon.profileId <= 0 ||
            activeBooking.profileId == salon.profileId);
    final normalizedSavedNumber = isSameSalon
        ? _normalizeTokenNumber(activeBooking.queuNumber)
        : '';

    var matchedIndex = -1;
    var assignedNextWaiting = false;
    var cumulativeWaitBefore = 0;
    final domainEntries = <QueueEntry>[];

    for (var i = 0; i < rawEntries.length; i++) {
      final dto = rawEntries[i];
      final tokenStatus = QueueTokenStatus.fromApi(dto.status);
      final isNextWaiting =
          !assignedNextWaiting && tokenStatus == QueueTokenStatus.waiting;
      if (isNextWaiting) {
        assignedNextWaiting = true;
      }
      final matchesById = activeQueuId > 0 && dto.queuId == activeQueuId;
      final matchesByNumber = isSameSalon &&
          (dto.queuId <= 0 || activeQueuId <= 0) &&
          normalizedSavedNumber.isNotEmpty &&
          _normalizeTokenNumber(dto.queuNumber) == normalizedSavedNumber;
      final isUser = matchesById || matchesByNumber;
      if (isUser) {
        matchedIndex = i;
      }

      final entryDuration =
          (dto.approxTimeMinutes != null && dto.approxTimeMinutes! > 0)
              ? dto.approxTimeMinutes!
              : avgMinutes;
      final int estimatedWait;
      if (tokenStatus == QueueTokenStatus.running) {
        estimatedWait = 0;
        cumulativeWaitBefore += entryDuration;
      } else if (tokenStatus == QueueTokenStatus.waiting) {
        estimatedWait = cumulativeWaitBefore;
        cumulativeWaitBefore += entryDuration;
      } else {
        estimatedWait = 0;
      }

      domainEntries.add(
        dto.toDomain(
          index: i,
          isCurrentUser: isUser,
          estimatedMinutesPerClient: avgMinutes,
          estimatedWaitMinutes: estimatedWait,
          isNextWaiting: isNextWaiting,
        ),
      );
    }

    final hasUserToken = matchedIndex >= 0;
    final activeQueueCount = domainEntries
        .where(
          (e) =>
              e.tokenStatus == QueueTokenStatus.waiting ||
              e.tokenStatus == QueueTokenStatus.running,
        )
        .length;
    final peopleAhead = hasUserToken
        ? domainEntries
            .take(matchedIndex)
            .where(
              (e) =>
                  e.tokenStatus == QueueTokenStatus.waiting ||
                  e.tokenStatus == QueueTokenStatus.running,
            )
            .length
        : activeQueueCount;
    final queuePosition = hasUserToken
        ? (domainEntries[matchedIndex].tokenStatus == QueueTokenStatus.running
            ? 1
            : peopleAhead + 1)
        : 0;
    final estimatedTurnMinutes = hasUserToken
        ? domainEntries[matchedIndex].estimatedMinutes
        : cumulativeWaitBefore;
    final userTokenApproxMinutes =
        hasUserToken ? domainEntries[matchedIndex].approxTimeMinutes : null;

    final userTokenNumber = hasUserToken
        ? domainEntries[matchedIndex].queuNumber
        : ((isSameSalon && activeBooking.queuNumber.trim().isNotEmpty)
            ? activeBooking.queuNumber.trim()
            : (domainEntries.isNotEmpty ? domainEntries.first.queuNumber : '--'));

    String alertTitle;
    String alertSubtitle;
    if (hasUserToken &&
        domainEntries[matchedIndex].tokenStatus == QueueTokenStatus.running) {
      alertTitle = 'It is your turn now!';
      alertSubtitle = userTokenApproxMinutes != null
          ? 'Please step up right away • ~$userTokenApproxMinutes mins'
          : 'Please step up right away';
    } else if (hasUserToken && peopleAhead == 0) {
      alertTitle = 'You are next in line!';
      alertSubtitle = userTokenApproxMinutes != null
          ? 'Next up • Service ~$userTokenApproxMinutes mins'
          : 'Please proceed to the salon waiting lounge';
    } else if (hasUserToken) {
      alertTitle = 'Your token is active in queue';
      alertSubtitle =
          '$peopleAhead ${peopleAhead == 1 ? 'patron' : 'patrons'} ahead • Est. wait ~$estimatedTurnMinutes mins';
    } else {
      alertTitle = 'Live Salon Queue';
      alertSubtitle =
          '$activeQueueCount ${activeQueueCount == 1 ? 'token' : 'tokens'} active • Total wait ~$cumulativeWaitBefore mins';
    }

    return LiveQueueStatus(
      sequenceNo: salon.sequenceNo,
      salonUserId: salon.salonUserId,
      salonName: salon.name,
      userTokenNumber: userTokenNumber,
      hasActiveUserToken: hasUserToken,
      alertTitle: alertTitle,
      alertSubtitle: alertSubtitle,
      peopleAheadCount: peopleAhead,
      averageMinutesPerClient: avgMinutes,
      queuePosition: queuePosition,
      estimatedTurnMinutes: estimatedTurnMinutes,
      userTokenApproxMinutes: userTokenApproxMinutes,
      entries: domainEntries,
      lastUpdatedAt: DateTime.now(),
    );
  }
}
