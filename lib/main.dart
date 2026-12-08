import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'app.dart';
import 'core/di/providers.dart';
import 'core/notifications/fcm_notification_service.dart';

/// Application entry point for Android, iOS, and Web targets.
///
/// Initializes Firebase Cloud Messaging (when configured), configures clean
/// path-based URLs for Flutter Web, and wraps the widget tree in Riverpod's
/// [ProviderScope] for compile-safe state management.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();

  final fcmService = FirebaseFcmService();
  await fcmService.initialize();

  runApp(
    ProviderScope(
      overrides: [
        fcmServiceProvider.overrideWithValue(fcmService),
      ],
      child: const QKaroSalonApp(),
    ),
  );
}
