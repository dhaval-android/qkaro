import 'package:equatable/equatable.dart';

/// Canonical token status values matching the QKaro backend Odoo selection.
enum QueueTokenStatus {
  /// Patron is waiting in the salon queue (`waiting`).
  waiting('waiting', 'Waiting'),

  /// Patron is currently live / being served (`running`).
  running('running', 'Running'),

  /// Patron visit has been completed (`visited`).
  visited('visited', 'Visited'),

  /// Token booking was cancelled (`cancelled`).
  cancelled('cancelled', 'Cancelled');

  const QueueTokenStatus(this.apiValue, this.label);

  /// Exact backend selection key (`waiting`, `running`, `visited`, `cancelled`).
  final String apiValue;

  /// Human-readable label shown in owner and customer UI badges.
  final String label;

  /// Maps raw server status strings into a [QueueTokenStatus].
  static QueueTokenStatus fromApi(String raw) {
    final normalized = raw.toLowerCase().trim();
    if (normalized == 'running' ||
        normalized == 'live' ||
        normalized == 'in_chair' ||
        normalized == 'serving' ||
        normalized == 'in_progress' ||
        normalized == 'active') {
      return QueueTokenStatus.running;
    }
    if (normalized == 'visited' ||
        normalized == 'completed' ||
        normalized == 'done' ||
        normalized == 'served') {
      return QueueTokenStatus.visited;
    }
    if (normalized == 'cancelled' || normalized == 'canceled') {
      return QueueTokenStatus.cancelled;
    }
    return QueueTokenStatus.waiting;
  }
}

/// Stage of an individual entry inside the live token queue feed.
enum QueueEntryStage {
  /// Currently live / being served (`running`).
  inChair('Running'),

  /// Immediately next to enter a chair.
  upNext('Up Next'),

  /// Waiting in the live salon queue (`waiting`).
  waiting('Waiting'),

  /// Completed service (`visited`).
  completed('Completed'),

  /// Cancelled token (`cancelled`).
  cancelled('Cancelled');

  const QueueEntryStage(this.label);

  /// Badge text rendered beside the token number.
  final String label;

  /// Parses an API `status` string into a [QueueEntryStage].
  static QueueEntryStage fromApi(
    String raw, {
    required int index,
    bool isNextWaiting = false,
  }) {
    final tokenStatus = QueueTokenStatus.fromApi(raw);
    switch (tokenStatus) {
      case QueueTokenStatus.running:
        return QueueEntryStage.inChair;
      case QueueTokenStatus.visited:
        return QueueEntryStage.completed;
      case QueueTokenStatus.cancelled:
        return QueueEntryStage.cancelled;
      case QueueTokenStatus.waiting:
        if (isNextWaiting || index == 0) {
          return QueueEntryStage.upNext;
        }
        return QueueEntryStage.waiting;
    }
  }
}

/// Single row in the live salon queue list from `/api/qkaro/salon/live_status`.
class QueueEntry extends Equatable {
  /// Creates an immutable [QueueEntry].
  const QueueEntry({
    required this.queuId,
    required this.queuNumber,
    required this.visitorName,
    required this.gender,
    required this.rawStatus,
    this.tokenStatus = QueueTokenStatus.waiting,
    required this.orderIndex,
    required this.stage,
    required this.estimatedMinutes,
    this.approxTimeMinutes,
    this.phone = '',
    this.age,
    this.note = '',
    this.arrivalTime = '',
    this.isCurrentUser = false,
  });

  /// Backend queue ID (`queu_id`).
  final int queuId;

  /// Display token number (`queu_number`, e.g., `001`).
  final String queuNumber;

  /// Patron name (`name`).
  final String visitorName;

  /// Patron gender (`gender`).
  final String gender;

  /// Raw backend status string (`status`, e.g., `waiting`).
  final String rawStatus;

  /// Normalized server token status (`waiting`, `running`, `visited`, `cancelled`).
  final QueueTokenStatus tokenStatus;

  /// 1-based queue order index.
  final int orderIndex;

  /// Derived display stage.
  final QueueEntryStage stage;

  /// Estimated wait minutes ahead of this entry.
  final int estimatedMinutes;

  /// Per-token approximate duration in minutes (`approx_time`), if provided.
  final int? approxTimeMinutes;

  /// Optional customer phone returned for salon owner queue views.
  final String phone;

  /// Optional customer age.
  final int? age;

  /// Optional visit note or requested service summary.
  final String note;

  /// Optional check-in / arrival time label.
  final String arrivalTime;

  /// Whether this entry matches the active customer's booked `queu_id`.
  final bool isCurrentUser;

  /// Returns an updated copy of this [QueueEntry].
  QueueEntry copyWith({
    String? rawStatus,
    QueueTokenStatus? tokenStatus,
    QueueEntryStage? stage,
  }) {
    final nextStatus = tokenStatus ?? this.tokenStatus;
    return QueueEntry(
      queuId: queuId,
      queuNumber: queuNumber,
      visitorName: visitorName,
      gender: gender,
      rawStatus: rawStatus ?? nextStatus.apiValue,
      tokenStatus: nextStatus,
      orderIndex: orderIndex,
      stage: stage ?? this.stage,
      estimatedMinutes: estimatedMinutes,
      approxTimeMinutes: approxTimeMinutes,
      phone: phone,
      age: age,
      note: note,
      arrivalTime: arrivalTime,
      isCurrentUser: isCurrentUser,
    );
  }

  /// Human-readable subtitle rendered below the token number.
  String get subtitle {
    final formattedGender = gender.isNotEmpty
        ? '${gender[0].toUpperCase()}${gender.substring(1).toLowerCase()}'
        : '';
    if (isCurrentUser) {
      return formattedGender.isEmpty
          ? '$visitorName • Your Active Token'
          : '$visitorName ($formattedGender) • Your Active Token';
    }
    return formattedGender.isEmpty
        ? visitorName
        : '$visitorName • $formattedGender';
  }

  @override
  List<Object?> get props => <Object?>[
        queuId,
        queuNumber,
        visitorName,
        gender,
        rawStatus,
        tokenStatus,
        orderIndex,
        stage,
        estimatedMinutes,
        approxTimeMinutes,
        phone,
        age,
        note,
        arrivalTime,
        isCurrentUser,
      ];
}

/// Real-time snapshot of the salon queue returned by `/api/qkaro/salon/live_status`.
class LiveQueueStatus extends Equatable {
  /// Creates an immutable [LiveQueueStatus] snapshot.
  const LiveQueueStatus({
    required this.sequenceNo,
    this.salonUserId = '',
    required this.salonName,
    required this.userTokenNumber,
    required this.hasActiveUserToken,
    required this.alertTitle,
    required this.alertSubtitle,
    required this.peopleAheadCount,
    required this.averageMinutesPerClient,
    required this.queuePosition,
    this.estimatedTurnMinutes,
    this.userTokenApproxMinutes,
    required this.entries,
    required this.lastUpdatedAt,
  });

  /// Salon sequence number (retained internally for backward compatibility).
  final String sequenceNo;

  /// Salon user ID (`salon_user_id`).
  final String salonUserId;

  /// Salon display name.
  final String salonName;

  /// User's token number if booked, or the first active token in queue.
  final String userTokenNumber;

  /// Whether the current user has a matched token inside [entries].
  final bool hasActiveUserToken;

  /// Banner headline.
  final String alertTitle;

  /// Banner subtext.
  final String alertSubtitle;

  /// Number of patrons currently ahead of the user (or total waiting if unbooked).
  final int peopleAheadCount;

  /// Estimated average minutes per client.
  final int averageMinutesPerClient;

  /// User's 1-based position in line (`0` when viewing live status without booking).
  final int queuePosition;

  /// Total estimated wait minutes before the user's recent token turn
  /// (or total active queue duration when viewing without a booked token).
  final int? estimatedTurnMinutes;

  /// Approximate service duration (`approx_time`) of the user's recent token.
  final int? userTokenApproxMinutes;

  /// Ordered queue rows returned by `live_status_data`.
  final List<QueueEntry> entries;

  /// Timestamp of the most recent successful sync.
  final DateTime lastUpdatedAt;

  @override
  List<Object?> get props => <Object?>[
        sequenceNo,
        salonUserId,
        salonName,
        userTokenNumber,
        hasActiveUserToken,
        alertTitle,
        alertSubtitle,
        peopleAheadCount,
        averageMinutesPerClient,
        queuePosition,
        estimatedTurnMinutes,
        userTokenApproxMinutes,
        entries,
        lastUpdatedAt,
      ];
}
