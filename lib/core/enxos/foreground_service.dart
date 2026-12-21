import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

@pragma('vm:entry-point')
void enxosForegroundTaskStart() {
  FlutterForegroundTask.setTaskHandler(EnxosTaskHandler());
}

class EnxosTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}

  @override
  Future<void> onRepeatEvent(DateTime timestamp) async {}

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}

  @override
  void onReceiveData(Object data) {}
}

class ForegroundServiceController {
  static final ValueNotifier<bool> running = ValueNotifier(false);

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static void initialize() {
    if (kIsWeb) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'enxos_foreground_service',
        channelName: 'Serviço enxOS',
        channelDescription: 'Indica que o serviço enxOS está ativo.',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(30000),
        autoRunOnBoot: false,
        autoRunOnMyPackageReplaced: false,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
  }

  static Future<bool> get isRunning async {
    final value =
        isSupported && await FlutterForegroundTask.isRunningService;
    running.value = value;
    return value;
  }

  static Future<bool> start({
    String notificationTitle = 'enxOS • PTT/POP (\$0)',
    String notificationText = 'Serviço enxOS em segundo plano ativo',
  }) async {
    if (!isSupported) return false;

    var permission = await FlutterForegroundTask.checkNotificationPermission();
    if (permission != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
      permission = await FlutterForegroundTask.checkNotificationPermission();
    }
    if (permission != NotificationPermission.granted) return false;

    if (await FlutterForegroundTask.isRunningService) {
      FlutterForegroundTask.updateService(
        notificationTitle: notificationTitle,
        notificationText: notificationText,
      );
      running.value = true;
      return true;
    }
    await FlutterForegroundTask.startService(
      serviceId: 410,
      notificationTitle: notificationTitle,
      notificationText: notificationText,
      callback: enxosForegroundTaskStart,
    );
    running.value = true;
    return true;
  }

  static Future<void> updateNotification({
    required String notificationTitle,
    required String notificationText,
  }) async {
    if (await isRunning) {
      FlutterForegroundTask.updateService(
        notificationTitle: notificationTitle,
        notificationText: notificationText,
      );
    }
  }

  static Future<void> stop() async {
    if (isSupported && await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
    running.value = false;
  }
}
