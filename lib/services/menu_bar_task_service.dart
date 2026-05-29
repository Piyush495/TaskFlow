import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/task.dart';

class MenuBarTaskService {
  static const _channel = MethodChannel('taskflow/menu_bar_tasks');
  static final _deadlineFormat = DateFormat.MMMd().add_jm();

  final _markDoneController = StreamController<String>.broadcast();

  MenuBarTaskService() {
    _channel.setMethodCallHandler(_handleMethodCall);
  }

  Stream<String> get markDoneRequests => _markDoneController.stream;

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    if (call.method == 'markTaskDone') {
      final args = call.arguments;
      final id = args is Map ? args['id'] as String? : null;
      if (id != null) _markDoneController.add(id);
    }
    return null;
  }

  void dispose() {
    _markDoneController.close();
  }

  Future<void> updateTasks(List<Task> tasks) async {
    if (kIsWeb || !Platform.isMacOS) return;

    final now = DateTime.now();
    final upcoming =
        tasks.where((task) => !task.isDone && task.deadlineAt != null).toList()
          ..sort((a, b) => a.deadlineAt!.compareTo(b.deadlineAt!));

    final payload = upcoming.map((task) {
      final deadline = task.deadlineAt!;
      return {
        'id': task.id,
        'title': task.title,
        'deadline': _deadlineFormat.format(deadline),
        'status': _deadlineStatus(deadline, now),
        'priority': task.priority.name,
      };
    }).toList();

    await _channel.invokeMethod('setUpcomingTasks', payload);
  }

  String _deadlineStatus(DateTime deadline, DateTime now) {
    final difference = deadline.difference(now);
    if (difference.isNegative) return 'Overdue';
    if (difference.inMinutes < 60) return 'Due in ${difference.inMinutes}m';
    if (difference.inHours < 24) return 'Due in ${difference.inHours}h';
    return 'Due in ${difference.inDays}d';
  }
}
