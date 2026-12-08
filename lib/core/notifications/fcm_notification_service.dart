import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Normalized QKaro notification model extracted from an FCM payload
/// (supporting data-only payloads such as
/// `{"title": "", "body": "message detail ", "order_id": "1024"}`).
class FcmNotificationPayload {
  /// Creates a normalized [FcmNotificationPayload].
  const FcmNotificationPayload({
    required this.notificationId,
    required this.title,
    required this.body,
    this.orderId = '',
    this.tokenNumber = '',
    this.summaryText,
    this.rawData = const <String, dynamic>{},
  });

  /// Stable positive 31-bit integer ID used when displaying system notifications.
  final int notificationId;

  /// Resolved display title (never empty even when server `data.title` is `""`).
  final String title;

  /// Resolved display body message.
  final String body;

  /// Optional order/token identifier (`order_id`, `queu_id`, etc.).
  final String orderId;

  /// Optional human-readable token number (`queu_number`, `token_number`).
  final String tokenNumber;

  /// Optional compact context label (e.g., `Order #1024`).
  final String? summaryText;

  /// Original normalized key/value map from FCM `data`.
  final Map<String, dynamic> rawData;

  /// Whether this payload carries enough content to present a notification.
  bool get hasDisplayContent =>
      body.isNotEmpty || orderId.isNotEmpty || tokenNumber.isNotEmpty;

  static String _cleanString(dynamic value) {
    if (value == null || value is bool) return '';
    final text = value.toString().trim();
    if (text.isEmpty || text.toLowerCase() == 'null') return '';
    return text;
  }

  static String _firstNonEmpty(List<dynamic> candidates) {
    for (final candidate in candidates) {
      final cleaned = _cleanString(candidate);
      if (cleaned.isNotEmpty) return cleaned;
    }
    return '';
  }

  /// Parses an FCM [RemoteMessage] into a custom [FcmNotificationPayload].
  factory FcmNotificationPayload.fromRemoteMessage(RemoteMessage message) {
    return FcmNotificationPayload.fromDataMap(
      message.data,
      notificationTitle: message.notification?.title,
      notificationBody: message.notification?.body,
      messageId: message.messageId,
    );
  }

  /// Parses a raw `data` map (optionally paired with FCM `notification` fields)
  /// into a normalized [FcmNotificationPayload].
  factory FcmNotificationPayload.fromDataMap(
    Map<String, dynamic> data, {
    String? notificationTitle,
    String? notificationBody,
    String? messageId,
  }) {
    final orderId = _firstNonEmpty(<dynamic>[
      data['order_id'],
      data['orderId'],
      data['queu_id'],
      data['que_id'],
      data['queue_id'],
      data['token_id'],
    ]);
    final tokenNumber = _firstNonEmpty(<dynamic>[
      data['queu_number'],
      data['token_number'],
      data['queue_number'],
      data['que_number'],
    ]);

    final rawTitle = _firstNonEmpty(<dynamic>[
      notificationTitle,
      data['title'],
      data['notification_title'],
      data['subject'],
    ]);
    final rawBody = _firstNonEmpty(<dynamic>[
      notificationBody,
      data['body'],
      data['message'],
      data['detail'],
      data['description'],
    ]);

    final resolvedTitle = rawTitle.isNotEmpty
        ? rawTitle
        : (tokenNumber.isNotEmpty
            ? 'QKaro Salon • Token #$tokenNumber'
            : (orderId.isNotEmpty
                ? 'QKaro Salon • Order #$orderId'
                : 'QKaro Salon'));

    final resolvedBody = rawBody.isNotEmpty
        ? rawBody
        : (tokenNumber.isNotEmpty
            ? 'Token #$tokenNumber status updated.'
            : (orderId.isNotEmpty
                ? 'Update available for Order #$orderId.'
                : 'Tap to open QKaro Salon.'));

    final summaryText = orderId.isNotEmpty
        ? 'Order #$orderId'
        : (tokenNumber.isNotEmpty ? 'Token #$tokenNumber' : null);

    final idSeed = _cleanString(messageId).isNotEmpty
        ? _cleanString(messageId).hashCode
        : (orderId.isNotEmpty
            ? Object.hash(orderId, resolvedBody)
            : DateTime.now().microsecondsSinceEpoch);
    final notificationId = (idSeed & 0x7fffffff) == 0 ? 1 : (idSeed & 0x7fffffff);

    return FcmNotificationPayload(
      notificationId: notificationId,
      title: resolvedTitle,
      body: resolvedBody,
      orderId: orderId,
      tokenNumber: tokenNumber,
      summaryText: summaryText,
      rawData: Map<String, dynamic>.from(data),
    );
  }

  /// Decodes a serialized tap payload JSON string back into [FcmNotificationPayload].
  static FcmNotificationPayload? tryFromPayloadJson(String? rawJson) {
    final trimmed = rawJson?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<String, dynamic>) return null;
      final nestedData = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : decoded;
      return FcmNotificationPayload.fromDataMap(
        nestedData,
        notificationTitle: decoded['title']?.toString(),
        notificationBody: decoded['body']?.toString(),
      );
    } catch (_) {
      return null;
    }
  }

  /// Encodes this payload for attaching to local notification tap callbacks.
  String toPayloadJson() => jsonEncode(<String, dynamic>{
        'title': title,
        'body': body,
        'order_id': orderId,
        'queu_number': tokenNumber,
        'data': rawData,
      });
}

/// Manages custom local tray & heads-up notifications rendered via
/// `flutter_local_notifications` in both foreground and background isolates.
class CustomLocalNotificationService {
  CustomLocalNotificationService._();

  /// Shared singleton instance used in both main and background isolates.
  static final CustomLocalNotificationService instance =
      CustomLocalNotificationService._();

  /// High-priority Android notification channel ID referenced by both the
  /// plugin and `AndroidManifest.xml`.
  static const String androidChannelId = 'qkaro_high_priority_channel';

  /// Human-readable channel title shown in Android system notification settings.
  static const String androidChannelName = 'Token & Order Updates';

  /// Channel description shown in Android system notification settings.
  static const String androidChannelDescription =
      'Real-time queue, token, and order updates from QKaro Salon.';

  static const Color _brandAccentColor = Color(0xFF154638);

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  void Function(FcmNotificationPayload payload)? _onTapCallback;

  /// Initializes the local notification plugin and creates the Android
  /// high-importance channel.
  Future<void> ensureInitialized({
    bool isBackgroundIsolate = false,
    void Function(FcmNotificationPayload payload)? onTap,
  }) async {
    if (onTap != null) {
      _onTapCallback = onTap;
    }
    if (_initialized) return;
    if (kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }

    const androidSettings = AndroidInitializationSettings('@drawable/ic_stat_qkaro');
    final darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: !isBackgroundIsolate,
      requestBadgePermission: !isBackgroundIsolate,
      requestSoundPermission: !isBackgroundIsolate,
      defaultPresentAlert: true,
      defaultPresentBanner: true,
      defaultPresentList: true,
      defaultPresentSound: true,
    );

    await _plugin.initialize(
      settings: InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      ),
      onDidReceiveNotificationResponse: (response) {
        final payload = FcmNotificationPayload.tryFromPayloadJson(
          response.payload,
        );
        if (payload != null) {
          _onTapCallback?.call(payload);
        }
      },
    );

    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          androidChannelId,
          androidChannelName,
          description: androidChannelDescription,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          showBadge: true,
          enableLights: true,
          ledColor: _brandAccentColor,
        ),
      );
      if (!isBackgroundIsolate) {
        await androidPlugin?.requestNotificationsPermission();
      }
    }

    _initialized = true;
  }

  /// Displays a custom heads-up / system-tray notification built from [message].
  Future<void> showFromRemoteMessage(
    RemoteMessage message, {
    bool isBackgroundIsolate = false,
  }) async {
    final parsed = FcmNotificationPayload.fromRemoteMessage(message);
    if (!parsed.hasDisplayContent) return;
    await showPayload(parsed, isBackgroundIsolate: isBackgroundIsolate);
  }

  /// Renders a custom notification for [payload] with `BigTextStyleInformation`,
  /// brand accent color, custom small icon, and order/token metadata.
  Future<void> showPayload(
    FcmNotificationPayload payload, {
    bool isBackgroundIsolate = false,
  }) async {
    if (kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }

    await ensureInitialized(isBackgroundIsolate: isBackgroundIsolate);

    final androidDetails = AndroidNotificationDetails(
      androidChannelId,
      androidChannelName,
      channelDescription: androidChannelDescription,
      icon: '@drawable/ic_stat_qkaro',
      largeIcon: const DrawableResourceAndroidBitmap('ic_launcher_foreground'),
      color: _brandAccentColor,
      importance: Importance.max,
      priority: Priority.max,
      playSound: true,
      enableVibration: true,
      enableLights: true,
      ledColor: _brandAccentColor,
      ledOnMs: 1000,
      ledOffMs: 500,
      autoCancel: true,
      visibility: NotificationVisibility.public,
      category: AndroidNotificationCategory.status,
      subText: payload.summaryText,
      ticker: payload.title,
      styleInformation: BigTextStyleInformation(
        payload.body,
        contentTitle: payload.title,
        summaryText: payload.summaryText ?? 'QKaro Salon',
      ),
    );

    final iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentList: true,
      presentSound: true,
      presentBadge: true,
      subtitle: payload.summaryText,
      threadIdentifier: payload.orderId.isNotEmpty
          ? 'qkaro_order_${payload.orderId}'
          : 'qkaro_updates',
    );

    await _plugin.show(
      id: payload.notificationId,
      title: payload.title,
      body: payload.body,
      notificationDetails: NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      ),
      payload: payload.toPayloadJson(),
    );
  }

  /// Returns the notification payload if a custom local notification launched
  /// the app from a terminated state.
  Future<FcmNotificationPayload?> getLaunchPayload() async {
    if (kIsWeb) return null;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return null;
    }
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details == null || !details.didNotificationLaunchApp) return null;
      return FcmNotificationPayload.tryFromPayloadJson(
        details.notificationResponse?.payload,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Top-level background/terminated FCM handler invoked in its own isolate.
///
/// Handles data-only FCM pushes (`notification == null`) by rendering our custom
/// local notification in the system tray rather than relying on the default FCM tray.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    if (message.notification == null) {
      await CustomLocalNotificationService.instance.showFromRemoteMessage(
        message,
        isBackgroundIsolate: true,
      );
    }
    if (kDebugMode) {
      debugPrint(
        '[FCM] Background message: ${message.messageId} '
        'title=${message.notification?.title} body=${message.notification?.body} '
        'data=${message.data}',
      );
    }
  } catch (error) {
    if (kDebugMode) {
      debugPrint('[FCM] Background handler skipped: $error');
    }
  }
}

/// Abstract provider interface for fetching the active FCM registration token.
abstract interface class FcmTokenProvider {
  /// Returns the current device FCM registration token, or empty string when
  /// push messaging is unavailable on the current platform.
  Future<String> getDeviceToken();
}

/// Firebase Cloud Messaging integration for Android & iOS push notifications.
class FirebaseFcmService implements FcmTokenProvider {
  /// Creates a [FirebaseFcmService].
  FirebaseFcmService();

  bool _initialized = false;
  String? _cachedToken;
  FcmNotificationPayload? _pendingLaunchPayload;
  final StreamController<RemoteMessage> _foregroundController =
      StreamController<RemoteMessage>.broadcast();
  final StreamController<FcmNotificationPayload> _tapController =
      StreamController<FcmNotificationPayload>.broadcast();
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;

  /// Broadcast stream of FCM messages received while the app is foregrounded.
  Stream<RemoteMessage> get onForegroundMessage => _foregroundController.stream;

  /// Broadcast stream of normalized payloads when the user taps a notification.
  Stream<FcmNotificationPayload> get onNotificationTap => _tapController.stream;

  /// Consumes and clears any notification payload that cold-launched the app.
  FcmNotificationPayload? takePendingLaunchPayload() {
    final pending = _pendingLaunchPayload;
    _pendingLaunchPayload = null;
    return pending;
  }

  void _emitTap(FcmNotificationPayload payload) {
    if (!_tapController.isClosed) {
      _tapController.add(payload);
    }
  }

  /// Initializes Firebase Core, custom local notifications, and FCM listeners
  /// safely across platforms.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    if (kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      await CustomLocalNotificationService.instance.ensureInitialized(
        isBackgroundIsolate: false,
        onTap: _emitTap,
      );

      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      // Render foreground notifications via CustomLocalNotificationService so
      // both data-only and standard payloads use our unified custom layout.
      await messaging.setForegroundNotificationPresentationOptions(
        alert: false,
        badge: true,
        sound: false,
      );

      // ignore: deprecated_member_use
      _tokenRefreshSub = messaging.onTokenRefresh.listen((newToken) {
        _cachedToken = newToken.trim();
        if (kDebugMode) {
          debugPrint('[FCM] Refreshed device_token: $_cachedToken');
        }
      });

      _foregroundSub = FirebaseMessaging.onMessage.listen((message) async {
        if (kDebugMode) {
          debugPrint(
            '[FCM] Foreground message: ${message.notification?.title} '
            '- ${message.notification?.body} data=${message.data}',
          );
        }
        try {
          await CustomLocalNotificationService.instance.showFromRemoteMessage(
            message,
            isBackgroundIsolate: false,
          );
        } catch (error) {
          if (kDebugMode) {
            debugPrint('[FCM] Custom notification display skipped: $error');
          }
        }
        if (!_foregroundController.isClosed) {
          _foregroundController.add(message);
        }
      });

      _openedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
        if (kDebugMode) {
          debugPrint('[FCM] Notification opened app: ${message.messageId}');
        }
        _emitTap(FcmNotificationPayload.fromRemoteMessage(message));
      });

      final localLaunchPayload =
          await CustomLocalNotificationService.instance.getLaunchPayload();
      if (localLaunchPayload != null) {
        _pendingLaunchPayload = localLaunchPayload;
      } else {
        final initialFcmMessage = await messaging.getInitialMessage();
        if (initialFcmMessage != null) {
          _pendingLaunchPayload =
              FcmNotificationPayload.fromRemoteMessage(initialFcmMessage);
        }
      }

      await getDeviceToken();
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[FCM] Firebase initialization skipped: $error');
      }
    }
  }

  @override
  Future<String> getDeviceToken() async {
    final existing = _cachedToken?.trim() ?? '';
    if (existing.isNotEmpty) return existing;

    if (kIsWeb) return '';
    try {
      if (Firebase.apps.isEmpty) {
        await initialize();
      }
      if (Firebase.apps.isEmpty) return '';
      // ignore: deprecated_member_use
      final token = (await FirebaseMessaging.instance.getToken())?.trim() ?? '';
      if (token.isNotEmpty) {
        _cachedToken = token;
        if (kDebugMode) {
          debugPrint('[FCM] Active device_token: $token');
        }
      }
      return token;
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[FCM] Unable to fetch device_token: $error');
      }
      return '';
    }
  }

  /// Releases stream subscriptions created during initialization.
  void dispose() {
    _tokenRefreshSub?.cancel();
    _foregroundSub?.cancel();
    _openedAppSub?.cancel();
    _foregroundController.close();
    _tapController.close();
  }
}
