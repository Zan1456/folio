// ignore_for_file: avoid_print

import 'dart:io';
import 'dart:ui' show DartPluginRegistrant;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:folio/helpers/notification_checker.dart';
import 'package:folio/models/settings.dart';

// Keep this enum — used by DatabaseStore/Query for last_seen tracking
enum LastSeenCategory { grade, surprisegrade, absence, message, lesson }

/// The topic the GitHub Actions workflow (.github/workflows/push-wakeup.yml)
/// sends the wakeup pushes to.
const _wakeupTopic = 'wakeup';
const _wakeupType = 'wakeup';

/// Runs in its own isolate when a push arrives while the app is in the
/// background or closed, so it has none of the app's state.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (message.data['type'] != _wakeupType) return;
  DartPluginRegistrant.ensureInitialized();
  await Firebase.initializeApp();
  await NotificationChecker.run();
}

enum NotificationRegistrationStatus {
  /// Subscribed to the wakeups and allowed to show notifications.
  registered,

  /// The user didn't allow notifications.
  permissionDenied,

  /// Notifications are turned off in the app, or not supported here.
  notRegistered,

  /// Could not get an FCM token from Firebase.
  noToken,
}

/// Push notifications work like this: a GitHub Actions workflow sends a data
/// only "wakeup" push to the [_wakeupTopic] topic every hour. The push carries
/// no data, it only wakes the app, which then fetches KRÉTA itself and shows a
/// local notification for what is new (see [NotificationChecker]).
/// Android only, the Firebase project is only set up for Android.
class NotificationHelper {
  static bool _ready = false;

  static bool get supported => !kIsWeb && Platform.isAndroid;

  /// Call once in main(), before runApp().
  static Future<void> setup() async {
    if (!supported) return;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      // a wakeup that arrives with the app open runs the same check here
      FirebaseMessaging.onMessage.listen((message) {
        if (message.data['type'] == _wakeupType) NotificationChecker.run();
      });
      await LocalNotifications.init();
      _ready = true;
    } catch (e) {
      print('NotificationHelper: setup failed: $e');
    }
  }

  /// Subscribes to the wakeups or drops them, as the settings say. Asks for
  /// the notification permission when subscribing and [askPermission] is set.
  static Future<void> sync(SettingsProvider settings,
      {bool askPermission = true}) async {
    if (!_ready) return;
    final messaging = FirebaseMessaging.instance;
    try {
      if (settings.notificationsEnabled) {
        if (askPermission) await messaging.requestPermission();
        await messaging.subscribeToTopic(_wakeupTopic);
      } else {
        await messaging.unsubscribeFromTopic(_wakeupTopic);
      }
    } catch (e) {
      print('NotificationHelper: topic change failed: $e');
    }
  }

  /// Status for the settings screen, without asking for anything.
  static Future<NotificationRegistrationStatus> checkStatus(
      SettingsProvider settings) async {
    if (!_ready || !settings.notificationsEnabled) {
      return NotificationRegistrationStatus.notRegistered;
    }
    try {
      final permission =
          await FirebaseMessaging.instance.getNotificationSettings();
      if (permission.authorizationStatus == AuthorizationStatus.denied) {
        return NotificationRegistrationStatus.permissionDenied;
      }
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return NotificationRegistrationStatus.noToken;
      return NotificationRegistrationStatus.registered;
    } catch (e) {
      return NotificationRegistrationStatus.noToken;
    }
  }
}
