import 'dart:convert';
import 'dart:io'; // ADDED for Platform check
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart'; // ADDED: Required to prevent Android 14 crash

import 'LoginScreen.dart';
import 'main_navigation.dart';
import 'location_callback_handler.dart';

const String API_URL = "https://stafftally.com/api";

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
FlutterLocalNotificationsPlugin();

/// BACKGROUND HANDLER
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  showNotification(message);
}

/// SHOW LOCAL NOTIFICATION
Future<void> showNotification(RemoteMessage message) async {
  const AndroidNotificationDetails androidDetails =
  AndroidNotificationDetails(
    'activity_channel',
    'Activity Notifications',
    importance: Importance.max,
    priority: Priority.high,
  );

  const NotificationDetails notificationDetails =
  NotificationDetails(android: androidDetails);

  await flutterLocalNotificationsPlugin.show(
    DateTime.now().millisecondsSinceEpoch ~/ 1000,
    message.notification?.title ?? "Notification",
    message.notification?.body ?? "",
    notificationDetails,
  );
}

/// SAVE TOKEN
Future<void> saveDeviceToken(String token) async {
  try {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? authToken = prefs.getString("token");

    if (authToken == null) return;

    await http.post(
      Uri.parse("$API_URL/save-device-token"),
      headers: {
        "Authorization": "Bearer $authToken",
        "Accept": "application/json"
      },
      body: {"token": token},
    );
  } catch (e) {
    print("Token save error: $e");
  }
}

/// INITIALIZE LOCAL NOTIFICATIONS
Future<void> initLocalNotifications() async {
  const AndroidInitializationSettings android =
  AndroidInitializationSettings('@mipmap/ic_launcher');

  const InitializationSettings settings =
  InitializationSettings(android: android);

  await flutterLocalNotificationsPlugin.initialize(settings);

  const AndroidNotificationChannel channel = AndroidNotificationChannel(
    'activity_channel',
    'Activity Notifications',
    importance: Importance.max,
  );

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);
}

/// INITIALIZE FCM
Future<void> initializeFCM() async {
  FirebaseMessaging messaging = FirebaseMessaging.instance;

  await messaging.requestPermission();

  String? token = await messaging.getToken();
  print("FCM TOKEN: $token");

  if (token != null) {
    await saveDeviceToken(token);
  }

  FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
    await saveDeviceToken(newToken);
  });

  /// FOREGROUND
  FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    showNotification(message);
  });

  /// CLICK
  FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
    print("Notification clicked: ${message.data}");
  });
}

/// ADDED: ANDROID 14 PERMISSION HANDLER
Future<void> requestRequiredPermissions() async {
  if (Platform.isAndroid) {
    // 1. Request standard location
    var locationStatus = await Permission.location.status;
    if (!locationStatus.isGranted) {
      await Permission.location.request();
    }

    // 2. Request Notification Permission (Required for Foreground Service)
    var notificationStatus = await Permission.notification.status;
    if (!notificationStatus.isGranted) {
      await Permission.notification.request();
    }
  }
}

void main() async {
  final WidgetsBinding widgetsBinding =
  WidgetsFlutterBinding.ensureInitialized();

  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  await Firebase.initializeApp();

  await initLocalNotifications();

  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  await initializeFCM();

  /// Check if opened via notification
  RemoteMessage? initialMessage =
  await FirebaseMessaging.instance.getInitialMessage();

  if (initialMessage != null) {
    print("App opened from notification");
  }

  /// CRITICAL FIX: Request permissions before starting the Foreground Service
  await requestRequiredPermissions();

  /// Start background service (Will no longer crash because permissions are granted)
  // Ensure that in location_callback_handler.dart, autoStart is set correctly
  try {
    await initializeService();
  } catch (e) {
    print("Error initializing background service: $e");
  }

  await Future.delayed(const Duration(seconds: 2));
  FlutterNativeSplash.remove();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  Future<bool> checkLoginStatus() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool("isLoggedIn") ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "StaffTally",
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: const Color(0xff004e9e),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff004e9e)),
      ),
      home: FutureBuilder<bool>(
        future: checkLoginStatus(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          bool isLoggedIn = snapshot.data!;

          return isLoggedIn
              ? const MainNavigation()
              : const LoginScreen();
        },
      ),
    );
  }
}