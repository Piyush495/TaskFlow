import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/task.dart';

enum DeadlineNotificationAction { completed, pending }

class DeadlineNotificationResponse {
  final String taskId;
  final DeadlineNotificationAction action;

  const DeadlineNotificationResponse({
    required this.taskId,
    required this.action,
  });
}

class NativeNotificationService {
  NativeNotificationService._();

  static final instance = NativeNotificationService._();
  static const _deadlineCategoryId = 'taskflow_deadline_actions';
  static const _completedActionId = 'taskflow_deadline_completed';
  static const _pendingActionId = 'taskflow_deadline_pending';

  final _notifications = FlutterLocalNotificationsPlugin();
  final _actionResponses =
      StreamController<DeadlineNotificationResponse>.broadcast();
  final List<DeadlineNotificationResponse> _pendingActionResponses = [];
  bool _initialized = false;
  bool _supported = false;

  Stream<DeadlineNotificationResponse> get actionResponses =>
      _actionResponses.stream;

  List<DeadlineNotificationResponse> takePendingActionResponses() {
    final responses = List<DeadlineNotificationResponse>.of(
      _pendingActionResponses,
    );
    _pendingActionResponses.clear();
    return responses;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    _supported = !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;
    if (!_supported) return;

    tz_data.initializeTimeZones();
    try {
      final timeZoneName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timeZoneName));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    final macOSSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      notificationCategories: [
        DarwinNotificationCategory(
          _deadlineCategoryId,
          actions: [
            DarwinNotificationAction.plain(
              _completedActionId,
              'Completed',
              options: {DarwinNotificationActionOption.foreground},
            ),
            DarwinNotificationAction.plain(
              _pendingActionId,
              'Pending',
              options: {DarwinNotificationActionOption.foreground},
            ),
          ],
        ),
      ],
    );

    await _notifications.initialize(
      InitializationSettings(macOS: macOSSettings),
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );

    await _notifications
        .resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, sound: true);
  }

  Future<void> scheduleTasks(List<Task> tasks) async {
    await initialize();
    if (!_supported) return;

    await _notifications.cancelAll();
    final now = DateTime.now();
    for (final task in tasks) {
      final deadline = task.deadlineAt;
      if (deadline == null || task.isDone) continue;

      final reminderAt = deadline.subtract(const Duration(minutes: 30));
      if (reminderAt.isAfter(now)) {
        await _schedule(
          id: _notificationId(task.id, 1),
          at: reminderAt,
          title: 'Task due soon',
          body: '"${task.title}" is due in 30 minutes.',
          payload: 'near:${task.id}',
        );
      }

      if (deadline.isAfter(now)) {
        await _schedule(
          id: _notificationId(task.id, 2),
          at: deadline,
          title: 'Deadline reached',
          body: '"${task.title}" is due now.',
          payload: 'deadline:${task.id}',
          categoryIdentifier: _deadlineCategoryId,
        );
      }
    }
  }

  Future<void> _schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String payload,
    String? categoryIdentifier,
  }) {
    return _notifications.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(at, tz.local),
      NotificationDetails(
        macOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentList: true,
          presentSound: true,
          threadIdentifier: 'taskflow-deadlines',
          categoryIdentifier: categoryIdentifier,
        ),
      ),
      payload: payload,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || !payload.startsWith('deadline:')) return;

    final taskId = payload.substring('deadline:'.length);
    final actionId = response.actionId;

    if (actionId == _completedActionId) {
      _emitActionResponse(
        DeadlineNotificationResponse(
          taskId: taskId,
          action: DeadlineNotificationAction.completed,
        ),
      );
    } else if (actionId == _pendingActionId) {
      _emitActionResponse(
        DeadlineNotificationResponse(
          taskId: taskId,
          action: DeadlineNotificationAction.pending,
        ),
      );
    }
  }

  void _emitActionResponse(DeadlineNotificationResponse response) {
    if (_actionResponses.hasListener) {
      _actionResponses.add(response);
    } else {
      _pendingActionResponses.add(response);
    }
  }

  int _notificationId(String taskId, int offset) {
    final parsed = int.tryParse(taskId);
    final stable =
        parsed ??
        taskId.codeUnits.fold<int>(
          0,
          (value, unit) => (value * 31 + unit) & 0x3fffffff,
        );
    return (stable.abs() % 100000000) * 10 + offset;
  }
}
