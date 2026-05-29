import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
// ignore: unnecessary_import
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../main.dart' show themeController;
import '../models/fine_settings.dart';
import '../models/task.dart';
import '../services/deadline_reminder_service.dart';
import '../services/extenzy_auth_service.dart';
import '../services/extenzy_payment_service.dart';
import '../services/fine_payment_storage.dart';
import '../services/fine_settings_storage.dart';
import '../services/menu_bar_task_service.dart';
import '../services/native_notification_service.dart';
import '../services/subscription_service.dart';
import '../services/task_storage.dart';
import '../theme/app_palette.dart';
import '../widgets/add_task_dialog.dart';
import 'fine_screen.dart';

part 'home/dashboard.dart';
part 'home/paywall.dart';
part 'home/workspace.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _storage = TaskStorage();
  final _fineSettingsStorage = FineSettingsStorage();
  final _finePaymentStorage = FinePaymentStorage();
  final _reminders = DeadlineReminderService();
  final _nativeNotifications = NativeNotificationService.instance;
  final _menuBarTasks = MenuBarTaskService();
  final _subscriptionService = SubscriptionService();
  final _payments = ExtenzyPaymentService();
  final List<Task> _tasks = [];
  final List<DeadlineNotificationResponse> _deferredNotificationActions = [];
  FineSettings _fineSettings = const FineSettings();
  Map<String, bool> _finePayments = {};
  Timer? _minuteTicker;
  Timer? _paymentPollTimer;
  StreamSubscription<DeadlineNotificationResponse>? _notificationActionSub;
  StreamSubscription<String>? _stickyMarkDoneSub;
  SubscriptionState? _subscriptionState;
  String? _selectedTaskId;
  bool _taskInfoVisible = true;
  bool _loading = true;
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _minuteTicker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() {});
        unawaited(_menuBarTasks.updateTasks(_tasks));
      }
    });
    _notificationActionSub = _nativeNotifications.actionResponses.listen(
      _handleDeadlineNotificationAction,
    );
    _stickyMarkDoneSub = _menuBarTasks.markDoneRequests.listen(_handleStickyMarkDone);
  }

  Future<void> _handleStickyMarkDone(String taskId) async {
    final task = _currentTask(taskId);
    if (task == null || task.isDone) return;
    await _toggleDone(task);
  }

  @override
  void dispose() {
    _minuteTicker?.cancel();
    _paymentPollTimer?.cancel();
    _notificationActionSub?.cancel();
    _stickyMarkDoneSub?.cancel();
    _reminders.cancelAll();
    super.dispose();
  }

  Future<void> _load() async {
    final loaded = await _storage.load();
    final settings = await _fineSettingsStorage.load();
    final subscription = await _subscriptionService.load();
    final payments = await _finePaymentStorage.load();
    setState(() {
      _tasks
        ..clear()
        ..addAll(loaded);
      _fineSettings = settings;
      _subscriptionState = subscription;
      _finePayments = payments;
      _selectedTaskId = null;
      _taskInfoVisible = loaded.isNotEmpty;
      _loading = false;
    });
    _flushDeferredNotificationActions();
    _scheduleReminders();
    unawaited(_menuBarTasks.updateTasks(_tasks));
    unawaited(_nativeNotifications.scheduleTasks(_tasks));
  }

  Future<void> _persist() async {
    await _storage.save(_tasks);
    await _menuBarTasks.updateTasks(_tasks);
    await _nativeNotifications.scheduleTasks(_tasks);
  }

  void _scheduleReminders() {
    _reminders.schedule(
      _tasks,
      onDeadlineNear: _showDeadlineNear,
      onDeadlineReached: _showDeadlineReached,
    );
  }

  Future<void> _showUpgradeDialog() async {
    final state = _subscriptionState;
    if (state == null) return;
    final plan = await showGeneralDialog<SubscriptionPlan>(
      context: context,
      barrierLabel: 'Upgrade',
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.18),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, _, _) => _UpgradeDialog(state: state),
      transitionBuilder: (_, animation, _, child) {
        final blur = 5.0 * animation.value;
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: FadeTransition(opacity: animation, child: child),
        );
      },
    );
    if (plan == null || !mounted) return;
    await _subscribeTo(plan);
  }

  Future<void> _subscribeTo(SubscriptionPlan plan) async {
    final state = _subscriptionState;
    if (state == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final userId = state.userIdForPlan(plan);
    final amount = plan == SubscriptionPlan.monthly ? 499 : 4999;
    final title = plan == SubscriptionPlan.monthly
        ? 'TaskFlow — Monthly Premium'
        : 'TaskFlow — Yearly Premium';

    try {
      final checkout = await _payments.initiatePayment(
        userId: userId,
        amountInSmallestUnit: amount,
        currency: 'usd',
        title: title,
        description: plan == SubscriptionPlan.monthly
            ? 'One month of premium access'
            : 'One year of premium access',
        paymentDetails: {
          'app': 'TaskFlow',
          'plan': plan.name,
          'platform': defaultTargetPlatform.name,
        },
      );

      final launched = await launchUrl(
        Uri.parse(checkout.url),
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw const ExtenzyException('Could not open checkout');
      }

      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Complete your purchase in the browser. We will detect the payment automatically.',
          ),
          duration: Duration(seconds: 6),
        ),
      );
      _startPaymentPoll(userId, plan);
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Payment failed: $e')),
      );
    }
  }

  void _startPaymentPoll(String userId, SubscriptionPlan plan) {
    _paymentPollTimer?.cancel();
    const pollInterval = Duration(seconds: 3);
    const pollTimeout = Duration(minutes: 10);
    final deadline = DateTime.now().add(pollTimeout);
    _paymentPollTimer = Timer.periodic(pollInterval, (timer) async {
      if (DateTime.now().isAfter(deadline)) {
        timer.cancel();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Stopped checking for payment after 10 minutes. '
              'If you completed payment, reopen the app to retry.',
            ),
          ),
        );
        return;
      }
      try {
        final status = await _payments.checkStatus(userId);
        if (status == ExtenzyStatus.paid) {
          timer.cancel();
          await _onPaymentSucceeded(plan);
        }
      } catch (_) {
        // keep polling
      }
    });
  }

  Future<void> _onPaymentSucceeded(SubscriptionPlan plan) async {
    final updated = await _subscriptionService.markPaid(plan);
    if (!mounted) return;
    setState(() => _subscriptionState = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Payment successful — premium unlocked.'),
      ),
    );
  }

  Task? _currentTask(String id) {
    for (final task in _tasks) {
      if (task.id == id) return task;
    }
    return null;
  }

  Widget _buildShortcutsScope({required Widget child}) {
    return Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.keyN, control: true):
            const _NewTaskIntent(),
        SingleActivator(LogicalKeyboardKey.keyN, meta: true):
            const _NewTaskIntent(),
        const SingleActivator(LogicalKeyboardKey.delete): const _DeleteIntent(),
        const SingleActivator(LogicalKeyboardKey.backspace, meta: true):
            const _DeleteIntent(),
        const SingleActivator(LogicalKeyboardKey.space): const _ToggleIntent(),
        const SingleActivator(LogicalKeyboardKey.arrowDown):
            const _MoveSelectionIntent(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp):
            const _MoveSelectionIntent(-1),
        const SingleActivator(LogicalKeyboardKey.escape):
            const _ClearSelectionIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _NewTaskIntent: CallbackAction<_NewTaskIntent>(
            onInvoke: (_) {
              _addTask();
              return null;
            },
          ),
          _DeleteIntent: CallbackAction<_DeleteIntent>(
            onInvoke: (_) {
              final task = _selectedTaskId == null
                  ? null
                  : _currentTask(_selectedTaskId!);
              if (task != null) _deleteTask(task);
              return null;
            },
          ),
          _ToggleIntent: CallbackAction<_ToggleIntent>(
            onInvoke: (_) {
              final task = _selectedTaskId == null
                  ? null
                  : _currentTask(_selectedTaskId!);
              if (task != null) _toggleDone(task);
              return null;
            },
          ),
          _MoveSelectionIntent: CallbackAction<_MoveSelectionIntent>(
            onInvoke: (intent) {
              _moveSelection(intent.delta);
              return null;
            },
          ),
          _ClearSelectionIntent: CallbackAction<_ClearSelectionIntent>(
            onInvoke: (_) {
              if (_taskInfoVisible) {
                setState(() => _taskInfoVisible = false);
              }
              return null;
            },
          ),
        },
        child: Focus(autofocus: true, child: child),
      ),
    );
  }

  void _moveSelection(int delta) {
    if (_tasks.isEmpty) return;
    final currentIndex = _selectedTaskId == null
        ? -1
        : _tasks.indexWhere((t) => t.id == _selectedTaskId);
    final nextIndex = currentIndex < 0
        ? 0
        : (currentIndex + delta).clamp(0, _tasks.length - 1);
    setState(() {
      _selectedTaskId = _tasks[nextIndex].id;
      _taskInfoVisible = true;
    });
  }

  Future<void> _addTask() async {
    final result = await showDialog<Task>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AddTaskDialog(),
    );
    if (result == null) return;
    setState(() {
      _tasks.insert(0, result);
      _selectedTaskId = result.id;
      _taskInfoVisible = true;
    });
    await _persist();
    _scheduleReminders();
  }

  Future<void> _editTask(Task task) async {
    final result = await showDialog<Task>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AddTaskDialog(existing: task),
    );
    if (result == null) return;
    setState(() {
      _selectedTaskId = task.id;
      _taskInfoVisible = true;
    });
    await _persist();
    _scheduleReminders();
  }

  void _selectTask(Task task) {
    setState(() {
      if (_selectedTaskId == task.id) {
        _selectedTaskId = null;
        _taskInfoVisible = false;
      } else {
        _selectedTaskId = task.id;
        _taskInfoVisible = true;
      }
    });
  }

  Future<void> _toggleDone(Task task) async {
    HapticFeedback.lightImpact();
    setState(() {
      if (task.isDone) {
        task.markUndone();
      } else {
        task.markDone();
      }
      _selectedTaskId = task.id;
    });
    await _persist();
    _scheduleReminders();
  }

  Future<void> _deleteTask(Task task) async {
    HapticFeedback.mediumImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const _DialogIcon(
          icon: Icons.delete_outline,
          background: Color(0xFFEAF2FF),
          foreground: Color(0xFF0B5BD3),
        ),
        title: const Text(
          'Delete this task?',
          style: TextStyle(
            color: Color(0xFF0A1020),
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '"${task.title}" will be removed from your workspace permanently.',
              style: const TextStyle(
                color: Color(0xFF263149),
                fontSize: 15,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            const _DialogNote(
              icon: Icons.info_outline,
              label: 'This action removes the task from your list.',
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Delete'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF0B5BD3),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final originalIndex = _tasks.indexWhere((t) => t.id == task.id);
    if (originalIndex < 0) return;
    final removed = _tasks[originalIndex];
    setState(() {
      _tasks.removeAt(originalIndex);
      _selectedTaskId = null;
      _taskInfoVisible = _tasks.isNotEmpty;
    });
    await _persist();
    _scheduleReminders();

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    final controller = messenger.showSnackBar(
      SnackBar(
        content: Text('"${removed.title}" deleted'),
        duration: const Duration(days: 1),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            if (!mounted) return;
            setState(() {
              final insertAt = originalIndex.clamp(0, _tasks.length);
              _tasks.insert(insertAt, removed);
              _selectedTaskId = removed.id;
              _taskInfoVisible = true;
            });
            _persist();
            _scheduleReminders();
          },
        ),
      ),
    );
    Future.delayed(const Duration(seconds: 5), () {
      controller.close();
    });
  }

  Future<void> _handleDeadlineNotificationAction(
    DeadlineNotificationResponse response,
  ) async {
    if (_loading) {
      _deferredNotificationActions.add(response);
      return;
    }

    final task = _currentTask(response.taskId);
    if (!mounted || task == null) return;

    setState(() {
      task.deadlinePrompted = true;
      if (response.action == DeadlineNotificationAction.completed) {
        task.markDone();
      } else {
        task.markUndone();
      }
      _selectedTaskId = task.id;
      _taskInfoVisible = true;
    });

    await _persist();
    _scheduleReminders();

    if (!mounted) return;
    final message = response.action == DeadlineNotificationAction.completed
        ? '"${task.title}" marked completed.'
        : '"${task.title}" remains pending.';
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _flushDeferredNotificationActions() {
    _deferredNotificationActions.addAll(
      _nativeNotifications.takePendingActionResponses(),
    );
    final responses = List<DeadlineNotificationResponse>.of(
      _deferredNotificationActions,
    );
    _deferredNotificationActions.clear();

    for (final response in responses) {
      unawaited(_handleDeadlineNotificationAction(response));
    }
  }

  Future<void> _saveFineSettings(FineSettings settings) async {
    setState(() => _fineSettings = settings);
    await _fineSettingsStorage.save(settings);
    if (!mounted) return;
    _showSuccessToast(
      title: 'Fine settings saved',
      message: 'Your changes are stored.',
    );
  }

  Future<void> _recordFinePayment(DateTime day, bool paid) async {
    final key = FinePaymentStorage.dayKey(day);
    final next = Map<String, bool>.from(_finePayments);
    next[key] = paid;
    setState(() => _finePayments = next);
    await _finePaymentStorage.save(next);
  }

  Future<void> _seedDemoTasks() async {
    final now = DateTime.now();
    DateTime at(int daysAgo, int hour, [int minute = 0]) {
      final d = now.subtract(Duration(days: daysAgo));
      return DateTime(d.year, d.month, d.day, hour, minute);
    }

    final base = now.millisecondsSinceEpoch;
    String id(int n) => 'demo-${base + n}';

    final demos = <Task>[
      Task(
        id: id(1),
        title: 'Send weekly report',
        description: 'Compile metrics and email the team.',
        createdAt: at(8, 10),
        deadlineAt: at(7, 9),
        completedAt: at(7, 17),
        isDone: true,
        priority: TaskPriority.moderate,
        tags: ['Work'],
      ),
      Task(
        id: id(2),
        title: 'Code review backlog',
        description: 'Clear pending PRs from the team.',
        createdAt: at(7, 9),
        deadlineAt: at(5, 10),
        completedAt: at(4, 15),
        isDone: true,
        priority: TaskPriority.extreme,
        tags: ['Work', 'Code'],
      ),
      Task(
        id: id(3),
        title: 'Client presentation',
        description: 'Polish the deck for the quarterly review.',
        createdAt: at(6, 11),
        deadlineAt: at(3, 14),
        priority: TaskPriority.extreme,
        tags: ['Client'],
      ),
      Task(
        id: id(4),
        title: 'Database migration',
        description: 'Run the 0042 schema change.',
        createdAt: at(4, 9),
        deadlineAt: at(2, 11),
        completedAt: at(1, 20),
        isDone: true,
        priority: TaskPriority.moderate,
        tags: ['Backend'],
      ),
      Task(
        id: id(5),
        title: 'Sprint planning notes',
        description: "Write up tomorrow's agenda.",
        createdAt: at(2, 10),
        deadlineAt: at(1, 16),
        completedAt: at(1, 23),
        isDone: true,
        priority: TaskPriority.low,
        tags: ['Personal'],
      ),
    ];

    setState(() {
      _tasks.insertAll(0, demos);
      _taskInfoVisible = true;
    });
    await _persist();
    _scheduleReminders();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Added 5 demo tasks for the past week.')),
    );
  }

  void _showSuccessToast({required String title, required String message}) {
    final overlay = Overlay.of(context, rootOverlay: true);
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _SuccessToast(
        title: title,
        message: message,
        onDismissed: () => entry.remove(),
      ),
    );
    overlay.insert(entry);
  }

  void _navigateToFine() => setState(() => _selectedTab = 2);

  Future<void> _handleSignOut() async {
    await ExtenzyAuthService.instance.signOut();
  }

  Future<void> _showDeadlineNear(Task scheduledTask) async {
    final task = _currentTask(scheduledTask.id);
    if (!mounted || task == null || task.isDone || task.reminderNotified) {
      return;
    }

    setState(() => task.reminderNotified = true);
    await _persist();
    _scheduleReminders();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${task.title}" is due in about 30 minutes.'),
      ),
    );
  }

  Future<void> _showDeadlineReached(Task scheduledTask) async {
    final task = _currentTask(scheduledTask.id);
    if (!mounted || task == null || task.isDone || task.deadlinePrompted) {
      return;
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.macOS) {
      return;
    }

    setState(() => task.deadlinePrompted = true);
    await _persist();
    _scheduleReminders();
    if (!mounted) return;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const _DialogIcon(
          icon: Icons.timer_outlined,
          background: Color(0xFFEAF2FF),
          foreground: Color(0xFF0B5BD3),
        ),
        title: const Text('Deadline reached'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Did you complete "${task.title}"?'),
            const SizedBox(height: 14),
            const _DialogNote(
              icon: Icons.payments_outlined,
              label: 'Pending tasks continue to count delayed minutes.',
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Pending'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.check),
            label: const Text('Completed'),
          ),
        ],
      ),
    );

    if (!mounted || result == null) return;
    if (result) {
      setState(() => task.markDone());
      await _persist();
      _scheduleReminders();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Nice work. "${task.title}" is completed!')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '"${task.title}" stays pending. Mark it completed when you finish.',
          ),
        ),
      );
    }
  }

  int get _totalDelayMinutes {
    return _tasks.fold<int>(0, (total, task) => total + task.delayMinutes());
  }

  Widget? _topBarLeading() => null;

  bool get _isLocked {
    final state = _subscriptionState;
    if (state == null) return false;
    return !state.isInTrial && !state.isPaidActive;
  }

  @override
  Widget build(BuildContext context) {
    final visibleTasks = _tasks;
    final selectedTask = _selectedTaskId == null
        ? null
        : _currentTask(_selectedTaskId!);

    return Scaffold(
      backgroundColor: context.palette.scaffold,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                _buildShortcutsScope(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 980;
                  final tabContent = AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.02),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: KeyedSubtree(
                      key: ValueKey<int>(_selectedTab),
                      child: _selectedTab == 0
                          ? _DashboardScreen(
                              tasks: _tasks,
                              fineSettings: _fineSettings,
                              finePayments: _finePayments,
                              onRecordFinePayment: _recordFinePayment,
                              onToggleDone: _toggleDone,
                              onEdit: _editTask,
                              onDelete: _deleteTask,
                              onAddTask: _addTask,
                              onSeedDemo: _seedDemoTasks,
                              compact: !wide,
                            )
                          : _selectedTab == 2
                                ? FineScreen(
                                    tasks: _tasks,
                                    settings: _fineSettings,
                                    finePayments: _finePayments,
                                    onSave: _saveFineSettings,
                                  )
                                : _Workspace(
                                    tasks: visibleTasks,
                                    selectedTask: selectedTask,
                                    showTaskInfo: _taskInfoVisible,
                                    fineSettings: _fineSettings,
                                    totalDelayMinutes: _totalDelayMinutes,
                                    onSelect: _selectTask,
                                    onCloseTaskInfo: () => setState(
                                      () => _taskInfoVisible = false,
                                    ),
                                    onToggleDone: _toggleDone,
                                    onEdit: _editTask,
                                    onDelete: _deleteTask,
                                    onAddTask: _addTask,
                                    onFinePressed: _navigateToFine,
                                    compact: !wide,
                                  ),
                    ),
                  );

                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Sidebar(
                          selectedTab: _selectedTab,
                          onTabSelected: (index) =>
                              setState(() => _selectedTab = index),
                          onFinePressed: _navigateToFine,
                          subscriptionState: _subscriptionState,
                          onUpgradePressed: _showUpgradeDialog,
                          onSignOutPressed: _handleSignOut,
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              _TopBar(leading: _topBarLeading()),
                              Expanded(child: tabContent),
                            ],
                          ),
                        ),
                      ],
                    );
                  }

                  return Column(
                    children: [
                      const _TopBar(),
                      Expanded(child: tabContent),
                      _CompactBottomNav(
                        selectedTab: _selectedTab,
                        onTabSelected: (index) =>
                            setState(() => _selectedTab = index),
                        onAddTask: _addTask,
                      ),
                    ],
                  );
                },
              ),
            ),
                if (_isLocked)
                  _LockedPaywall(
                    state: _subscriptionState!,
                    onChoose: _subscribeTo,
                  ),
              ],
            ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final Widget? leading;
  const _TopBar({this.leading});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = themeController.isDark;
    return Container(
      height: 70,
      padding: const EdgeInsets.symmetric(horizontal: 30),
      color: Colors.transparent,
      child: Row(
        children: [
          Expanded(child: leading ?? const SizedBox.shrink()),
          IconButton(
            tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
            onPressed: themeController.toggle,
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              color: palette.topBarTextPrimary,
              size: 22,
            ),
          ),
          const SizedBox(width: 6),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                DateFormat.EEEE().format(DateTime.now()),
                style: TextStyle(
                  color: palette.topBarTextPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                DateFormat.yMMMd().format(DateTime.now()),
                style: TextStyle(
                  color: palette.topBarTextSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  final int selectedTab;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onFinePressed;
  final SubscriptionState? subscriptionState;
  final VoidCallback onUpgradePressed;
  final VoidCallback onSignOutPressed;

  const _Sidebar({
    required this.selectedTab,
    required this.onTabSelected,
    required this.onFinePressed,
    required this.subscriptionState,
    required this.onUpgradePressed,
    required this.onSignOutPressed,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = themeController.isDark;
    final sectionLabelColor =
        isDark ? palette.sidebarSubtitle : const Color(0xFF9CA3AF);
    return Container(
      width: 240,
      padding: const EdgeInsets.fromLTRB(14, 22, 14, 22),
      decoration: BoxDecoration(
        color: palette.sidebarBg,
        border: Border(right: BorderSide(color: palette.sidebarBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF2563EB), Color(0xFF0B3F9C)],
                    ),
                  ),
                  child: const Icon(
                    Icons.done_all,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'TaskFlow',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: palette.sidebarText,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Text(
              'WORKSPACE',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
                color: sectionLabelColor,
              ),
            ),
          ),
          _NavItem(
            icon: Icons.dashboard_outlined,
            label: 'Dashboard',
            selected: selectedTab == 0,
            onTap: () => onTabSelected(0),
          ),
          _NavItem(
            icon: Icons.check_circle_outline,
            label: 'My Tasks',
            selected: selectedTab == 1,
            onTap: () => onTabSelected(1),
          ),
          _NavItem(
            icon: Icons.payments_outlined,
            label: 'Fine',
            selected: selectedTab == 2,
            onTap: () => onTabSelected(2),
          ),
          const Spacer(),
          _UpgradeSidebarButton(
            subscriptionState: subscriptionState,
            onPressed: onUpgradePressed,
          ),
          const SizedBox(height: 8),
          _SignOutSidebarButton(onPressed: onSignOutPressed),
        ],
      ),
    );
  }
}

class _SignOutSidebarButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _SignOutSidebarButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? palette.sidebarSubtitle : const Color(0xFF6B7280);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.sidebarBorder),
          ),
          child: Row(
            children: [
              Icon(Icons.logout_rounded, size: 18, color: fg),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Sign out',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UpgradeSidebarButton extends StatelessWidget {
  final SubscriptionState? subscriptionState;
  final VoidCallback onPressed;

  const _UpgradeSidebarButton({
    required this.subscriptionState,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final state = subscriptionState;
    final isPremium = state?.isPremium ?? false;

    final label = isPremium ? 'Premium active' : 'Upgrade to Premium';
    final sublabel = isPremium && state?.paidThrough != null
        ? 'Until ${DateFormat.yMMMd().format(state!.paidThrough!)}'
        : null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          decoration: BoxDecoration(
            gradient: isPremium
                ? null
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [palette.accent, palette.accentDeep],
                  ),
            color: isPremium ? palette.softAccentBg : null,
            borderRadius: BorderRadius.circular(12),
            border: isPremium
                ? Border.all(color: palette.softAccentBorder)
                : null,
          ),
          child: Row(
            children: [
              Icon(
                isPremium
                    ? Icons.workspace_premium
                    : Icons.auto_awesome,
                size: 18,
                color: isPremium ? palette.textOnAccentSoft : Colors.white,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: isPremium
                            ? palette.textOnAccentSoft
                            : Colors.white,
                      ),
                    ),
                    if (sublabel != null)
                      Text(
                        sublabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: palette.textOnAccentSoft.withValues(alpha: 0.75),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = themeController.isDark;
    final defaultText =
        isDark ? palette.sidebarSubtitle : const Color(0xFF6B7280);
    final activeText = palette.sidebarText;
    final iconColor = selected ? activeText : defaultText;
    final textColor = selected ? activeText : defaultText;

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? palette.sidebarSelectedBg : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(icon, color: iconColor, size: 18),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    color: textColor,
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _TaskDetailPanel extends StatelessWidget {
  final Task task;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggleDone;

  const _TaskDetailPanel({
    required this.task,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleDone,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final priorityColor = _DashboardTaskCard._priorityColor(task.priority);
    final priorityLabel = _DashboardTaskCard._priorityLabel(task.priority);
    final (statusLabel, statusColor) = _DashboardTaskCard._statusFor(task);
    final deadline = task.deadlineAt;

    return Container(
      padding: const EdgeInsets.fromLTRB(28, 26, 28, 24),
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.cardBorder, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  task.title,
                  style: TextStyle(
                    color: task.isDone
                        ? palette.textSecondary
                        : palette.textPrimary,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    height: 1.2,
                  ),
                ),
              ),
              if (task.isDone) ...[
                const SizedBox(width: 12),
                const _CompletedBadge(),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 2),
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: priorityColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Wrap(
                  spacing: 18,
                  runSpacing: 6,
                  children: [
                    _DashboardKeyValue(
                      keyText: 'Priority:',
                      valueText: priorityLabel,
                      valueColor: priorityColor,
                    ),
                    _DashboardKeyValue(
                      keyText: 'Status:',
                      valueText: statusLabel,
                      valueColor: statusColor,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 26),
            child: _DashboardKeyValue(
              keyText: 'Created on:',
              valueText: DateFormat('dd/MM/yyyy').format(task.createdAt),
              valueColor: palette.textMuted,
            ),
          ),
          const SizedBox(height: 24),
          Divider(color: palette.cardBorder, height: 1),
          const SizedBox(height: 20),
          Text(
            'Task Description',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            task.description.isEmpty
                ? 'No description has been added for this task yet.'
                : task.description,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 15,
              height: 1.55,
            ),
          ),
          if (deadline != null) ...[
            const SizedBox(height: 20),
            Text(
              'Deadline',
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              DateFormat.yMMMMEEEEd().add_jm().format(deadline),
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _DetailActionButton(
                tooltip: task.isDone ? 'Mark as pending' : 'Mark as completed',
                icon: task.isDone ? Icons.replay : Icons.check,
                onPressed: onToggleDone,
                background: const Color(0xFFFFE9C8),
                foreground: const Color(0xFF865500),
              ),
              const SizedBox(width: 10),
              _DetailActionButton(
                tooltip: 'Delete task',
                icon: Icons.delete_outline,
                onPressed: onDelete,
                background: const Color(0xFFFFDDD4),
                foreground: const Color(0xFFB42318),
              ),
              const SizedBox(width: 10),
              _DetailActionButton(
                tooltip: 'Edit task',
                icon: Icons.edit_outlined,
                onPressed: onEdit,
                background: const Color(0xFFFFDDD4),
                foreground: const Color(0xFFB42318),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailActionButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final Color background;
  final Color foreground;

  const _DetailActionButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: foreground, size: 22),
        ),
      ),
    );
  }
}




class _DialogIcon extends StatelessWidget {
  final IconData icon;
  final Color background;
  final Color foreground;

  const _DialogIcon({
    required this.icon,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: foreground, size: 30),
    );
  }
}

class _DialogNote extends StatelessWidget {
  final IconData icon;
  final String label;

  const _DialogNote({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: palette.subtleSurface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: palette.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: palette.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}


class _TaskInfoPlaceholder extends StatelessWidget {
  const _TaskInfoPlaceholder();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 56),
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.cardBorder),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: palette.softAccentBg,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              Icons.touch_app_outlined,
              size: 34,
              color: palette.accent,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'No task selected',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Select a task to show task info.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.textMuted,
              fontSize: 14,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyWorkspace extends StatelessWidget {
  final VoidCallback onAddTask;

  const _EmptyWorkspace({required this.onAddTask});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Center(
      child: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
        tween: Tween(begin: 0, end: 1),
        builder: (context, value, child) {
          return Opacity(
            opacity: value,
            child: Transform.translate(
              offset: Offset(0, (1 - value) * 12),
              child: child,
            ),
          );
        },
        child: Container(
          width: 460,
          padding: const EdgeInsets.all(34),
          decoration: BoxDecoration(
            color: palette.cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: palette.cardBorder),
            boxShadow: [
              BoxShadow(
                color: palette.shadow,
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: palette.softAccentBg,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Icon(
                  Icons.checklist,
                  size: 42,
                  color: palette.accent,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Your day is a blank page',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Add a task with a deadline to start tracking delays and fines.',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textMuted, height: 1.4),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: onAddTask,
                icon: const Icon(Icons.add),
                label: const Text('Add your first task'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 14,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NewTaskIntent extends Intent {
  const _NewTaskIntent();
}

class _DeleteIntent extends Intent {
  const _DeleteIntent();
}

class _ToggleIntent extends Intent {
  const _ToggleIntent();
}

class _MoveSelectionIntent extends Intent {
  final int delta;
  const _MoveSelectionIntent(this.delta);
}

class _ClearSelectionIntent extends Intent {
  const _ClearSelectionIntent();
}

class _CompactBottomNav extends StatelessWidget {
  final int selectedTab;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onAddTask;

  const _CompactBottomNav({
    required this.selectedTab,
    required this.onTabSelected,
    required this.onAddTask,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: palette.bottomNavBg,
        border: Border(top: BorderSide(color: palette.bottomNavBorder)),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 14,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _CompactNavTab(
                icon: Icons.event_note_outlined,
                label: 'Dashboard',
                selected: selectedTab == 0,
                onTap: () => onTabSelected(0),
              ),
              _CompactNavTab(
                icon: Icons.task_outlined,
                label: 'Tasks',
                selected: selectedTab == 1,
                onTap: () => onTabSelected(1),
              ),
              _CompactNavAddButton(onTap: onAddTask),
              _CompactNavTab(
                icon: Icons.payments_outlined,
                label: 'Fine',
                selected: selectedTab == 2,
                onTap: () => onTabSelected(2),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactNavTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CompactNavTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = selected ? palette.bottomNavTabActive : palette.bottomNavTabInactive;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactNavAddButton extends StatelessWidget {
  final VoidCallback onTap;

  const _CompactNavAddButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Semantics(
        button: true,
        label: 'Add task',
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 50,
            height: 50,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF0B5BD3),
              boxShadow: [
                BoxShadow(
                  color: Color(0x332563EB),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(Icons.add, color: Colors.white, size: 26),
          ),
        ),
      ),
    );
  }
}

class _SuccessToast extends StatefulWidget {
  final String title;
  final String message;
  final VoidCallback onDismissed;

  const _SuccessToast({
    required this.title,
    required this.message,
    required this.onDismissed,
  });

  @override
  State<_SuccessToast> createState() => _SuccessToastState();
}

class _SuccessToastState extends State<_SuccessToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 220),
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _offset = Tween<Offset>(
      begin: const Offset(0, -0.25),
      end: Offset.zero,
    ).animate(_opacity);
    _controller.forward();
    Future.delayed(const Duration(milliseconds: 1700), () async {
      if (!mounted) return;
      await _controller.reverse();
      if (!mounted) return;
      widget.onDismissed();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: IgnorePointer(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 24),
              child: FadeTransition(
                opacity: _opacity,
                child: SlideTransition(
                  position: _offset,
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      constraints: const BoxConstraints(maxWidth: 360),
                      decoration: BoxDecoration(
                        color: palette.cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: palette.cardBorder),
                        boxShadow: [
                          BoxShadow(
                            color: palette.shadow,
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFFE7F8EE),
                            ),
                            child: const Icon(
                              Icons.check_circle,
                              color: Color(0xFF15803D),
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Flexible(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.title,
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.message,
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompletedBadge extends StatelessWidget {
  const _CompletedBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFE7F8EE),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFA7E0BC)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(Icons.check_circle, size: 14, color: Color(0xFF15803D)),
          SizedBox(width: 5),
          Text(
            'Completed',
            style: TextStyle(
              color: Color(0xFF15803D),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}
