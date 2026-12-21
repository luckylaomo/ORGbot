/// 后台保活：机器人是长驻进程，必须有前台服务兜着。
///
/// 为什么必须要：Android 在应用退到后台后会限制甚至冻结进程——
/// 网络连接被系统掐断（日志里表现为 `read ECONNABORTED`、关闭码 1006），
/// CPU 被挂起，重连定时器也跑不动。挂一个前台服务并显示常驻通知，
/// 系统才会把进程当作"用户知情且允许在跑"的应用，不再随便冻结。
library;

import 'package:flutter_foreground_task/flutter_foreground_task.dart';

/// 前台服务的回调必须是顶层函数。
@pragma('vm:entry-point')
void _serviceCallback() {
  FlutterForegroundTask.setTaskHandler(_KeepAliveHandler());
}

/// 前台服务里不需要跑 Dart 任务：机器人本身是独立子进程，
/// 这里只要把服务挂住、让系统不冻结本应用即可。
class _KeepAliveHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp) async {}
}

class KeepAlive {
  static bool _ready = false;

  /// 初始化。必须在启动机器人之前调用一次。
  static Future<void> init() async {
    if (_ready) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'orgbot_runtime',
        channelName: '机器人运行状态',
        channelDescription: '保持机器人在后台持续运行',
        // 低优先级：不要发出声音打断用户，但要常驻可见。
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        autoRunOnBoot: false,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
    _ready = true;
  }

  /// 申请通知权限（Android 13+ 不授权的话前台服务起不来）。
  static Future<bool> requestNotifications() async {
    final status = await FlutterForegroundTask.checkNotificationPermission();
    if (status == NotificationPermission.granted) return true;
    final r = await FlutterForegroundTask.requestNotificationPermission();
    return r == NotificationPermission.granted;
  }

  /// 请求忽略电池优化。不申请的话息屏后系统会冻结网络，消息就断了。
  static Future<void> requestIgnoreBattery() async {
    try {
      if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
        await FlutterForegroundTask.requestIgnoreBatteryOptimization();
      }
    } catch (_) {
      // 有些机型不支持这个跳转，忽略即可
    }
  }

  /// 开始保活：机器人启动后调用。
  static Future<void> start(String botName) async {
    await init();
    // 这两步是后台能持续收到消息的前提，缺一个都可能被系统掐掉。
    await requestNotifications();
    await requestIgnoreBattery();
    if (await FlutterForegroundTask.isRunningService) return;
    await FlutterForegroundTask.startService(
      serviceId: 4021,
      notificationTitle: 'ORG bot 运行中',
      notificationText: '$botName 正在后台运行',
      callback: _serviceCallback,
    );
  }

  /// 更新通知文字（切换机器人时用）。
  static Future<void> update(String botName) async {
    if (!await FlutterForegroundTask.isRunningService) return;
    await FlutterForegroundTask.updateService(
      notificationTitle: 'ORG bot 运行中',
      notificationText: '$botName 正在后台运行',
    );
  }

  /// 停止保活：机器人全部停止后调用。
  static Future<void> stop() async {
    try {
      if (await FlutterForegroundTask.isRunningService) {
        await FlutterForegroundTask.stopService();
      }
    } catch (_) {
      // 服务已经不在就不用管
    }
  }
}
