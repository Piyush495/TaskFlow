import 'dart:async';

import '../models/task.dart';

typedef TaskReminderCallback = Future<void> Function(Task task);

class DeadlineReminderService {
  final Map<String, Timer> _timers = {};

  void schedule(
    List<Task> tasks, {
    required TaskReminderCallback onDeadlineNear,
    required TaskReminderCallback onDeadlineReached,
  }) {
    cancelAll();
    final now = DateTime.now();

    for (final task in tasks) {
      final deadline = task.deadlineAt;
      if (task.isDone || deadline == null) continue;

      if (!task.reminderNotified) {
        final reminderAt = deadline.subtract(const Duration(minutes: 30));
        final reminderDelay = reminderAt.difference(now);
        if (!reminderDelay.isNegative) {
          _setTimer(
            '${task.id}-near',
            reminderDelay,
            () => onDeadlineNear(task),
          );
        } else if (deadline.isAfter(now)) {
          scheduleMicrotask(() => onDeadlineNear(task));
        }
      }

      if (!task.deadlinePrompted) { 
        final deadlineDelay = deadline.difference(now);
        if (!deadlineDelay.isNegative) {
          _setTimer(
            '${task.id}-deadline',
            deadlineDelay,
            () => onDeadlineReached(task),
          );
        } else {
          scheduleMicrotask(() => onDeadlineReached(task));
        }
      }
    }
  }

  void _setTimer(String id, Duration delay, Future<void> Function() callback) {
    _timers[id]?.cancel();
    _timers[id] = Timer(delay, () async {
      _timers.remove(id);
      await callback();
    });
  }

  void cancelAll() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
  }
}
