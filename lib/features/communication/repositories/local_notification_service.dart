import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Pembungkus tipis `flutter_local_notifications` untuk menampilkan notifikasi
/// sistem lokal saat pesan chat atau pembaruan status transaksi masuk (T18).
///
/// Menyediakan fallback aman ketika aplikasi dijalankan di Web/Chrome (`kIsWeb`),
/// lingkungan pengujian (unit/widget test), atau Mode Preview lokal.
class LocalNotificationService {
  LocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String androidChannelId = 'swara_notifications';
  static const String androidChannelName = 'Notifikasi SWARA';
  static const String androidChannelDescription =
      'Pemberitahuan pesan chat baru, status penawaran, reserved, Escrow, dan KYC.';

  final FlutterLocalNotificationsPlugin _plugin;

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  /// Bernilai `true` hanya pada platform mobile native (Android/iOS).
  bool get isNativePlatformSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Menginisialisasi plugin notifikasi lokal secara aman.
  ///
  /// Mengembalikan `false` tanpa melempar exception jika berjalan di Web/Chrome
  /// atau platform non-mobile.
  Future<bool> initialize({
    void Function(String? payload)? onTapNotification,
  }) async {
    if (_isInitialized) return true;
    if (!isNativePlatformSupported) {
      return false;
    }

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    try {
      final result = await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (response) {
          onTapNotification?.call(response.payload);
        },
      );

      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidImpl = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        await androidImpl?.requestNotificationsPermission();
      }

      _isInitialized = result ?? true;
      return _isInitialized;
    } catch (error) {
      debugPrint(
        'SWARA LocalNotificationService: inisialisasi dilewati ($error)',
      );
      _isInitialized = false;
      return false;
    }
  }

  /// Menampilkan notifikasi sistem lokal untuk pesan/status baru.
  ///
  /// Mengembalikan `true` jika berhasil dipicu ke OS, atau `false` jika berjalan
  /// di fallback aman (Web/Chrome, desktop/test, atau plugin belum siap).
  Future<bool> showNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!isNativePlatformSupported) {
      return false;
    }

    if (!_isInitialized) {
      final ok = await initialize();
      if (!ok) return false;
    }

    const androidDetails = AndroidNotificationDetails(
      androidChannelId,
      androidChannelName,
      channelDescription: androidChannelDescription,
      importance: Importance.high,
      priority: Priority.high,
    );

    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
    );

    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload,
      );
      return true;
    } catch (error) {
      debugPrint(
        'SWARA LocalNotificationService: gagal menampilkan notifikasi ($error)',
      );
      return false;
    }
  }
}
