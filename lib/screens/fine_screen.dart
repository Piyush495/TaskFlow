import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/fine_settings.dart';
import '../models/task.dart';
import '../services/fine_payment_storage.dart';
import '../theme/app_palette.dart';

enum FineRange { week, month, all, custom }

class FineScreen extends StatefulWidget {
  final List<Task> tasks;
  final FineSettings settings;
  final Map<String, bool> finePayments;
  final ValueChanged<FineSettings>? onSave;

  const FineScreen({
    super.key,
    required this.tasks,
    required this.settings,
    this.finePayments = const {},
    this.onSave,
  });

  @override
  State<FineScreen> createState() => _FineScreenState();
}

class _FineScreenState extends State<FineScreen> {
  static const _currencies = [
    ('AED', 'AED'),
    ('AUD', 'AUD'),
    ('BRL', 'BRL'),
    ('CAD', 'CAD'),
    ('CHF', 'CHF'),
    ('CNY', 'CNY'),
    ('DKK', 'DKK'),
    ('EUR', 'EUR'),
    ('GBP', 'GBP'),
    ('HKD', 'HKD'),
    ('IDR', 'IDR'),
    ('ILS', 'ILS'),
    ('INR', 'INR'),
    ('JPY', 'JPY'),
    ('KRW', 'KRW'),
    ('MXN', 'MXN'),
    ('NOK', 'NOK'),
    ('NZD', 'NZD'),
    ('PLN', 'PLN'),
    ('RUB', 'RUB'),
    ('SAR', 'SAR'),
    ('SEK', 'SEK'),
    ('SGD', 'SGD'),
    ('THB', 'THB'),
    ('USD', 'USD'),
  ];

  late final TextEditingController _rate;
  late String _currencyCode;
  late String _currencySymbol;
  late DateTime _selectedMonth;
  FineRange _range = FineRange.week;
  DateTimeRange? _customRange;

  @override
  void initState() {
    super.initState();
    _rate = TextEditingController(
      text: widget.settings.ratePerMinute == 0
          ? ''
          : widget.settings.ratePerMinute.toStringAsFixed(2),
    );
    _currencyCode = widget.settings.currencyCode;
    _currencySymbol = widget.settings.currencySymbol;
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
  }

  @override
  void dispose() {
    _rate.dispose();
    super.dispose();
  }

  double get _rateValue => double.tryParse(_rate.text.trim()) ?? 0;

  List<Task> get _delayedTasks {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final weekEndExclusive = weekStart.add(const Duration(days: 7));
    return widget.tasks.where((task) {
      if (task.delayMinutes() <= 0) return false;
      final deadline = task.deadlineAt;
      if (deadline == null) return false;
      return !deadline.isBefore(weekStart) &&
          deadline.isBefore(weekEndExclusive);
    }).toList()
      ..sort((a, b) => b.delayMinutes().compareTo(a.delayMinutes()));
  }

  bool _isInRange(Task task) {
    switch (_range) {
      case FineRange.all:
        return true;
      case FineRange.week:
        final deadline = task.deadlineAt;
        if (deadline == null) return false;
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final weekStart = today.subtract(Duration(days: today.weekday - 1));
        final weekEndExclusive = weekStart.add(const Duration(days: 7));
        return !deadline.isBefore(weekStart) &&
            deadline.isBefore(weekEndExclusive);
      case FineRange.month:
        final deadline = task.deadlineAt;
        if (deadline == null) return false;
        return deadline.year == _selectedMonth.year &&
            deadline.month == _selectedMonth.month;
      case FineRange.custom:
        final deadline = task.deadlineAt;
        if (deadline == null) return false;
        final range = _customRange;
        if (range == null) return false;
        final startDay =
            DateTime(range.start.year, range.start.month, range.start.day);
        final endExclusive =
            DateTime(range.end.year, range.end.month, range.end.day)
                .add(const Duration(days: 1));
        return !deadline.isBefore(startDay) && deadline.isBefore(endExclusive);
    }
  }

  int get _rangeDelayMinutes {
    return widget.tasks
        .where(_isInRange)
        .fold<int>(0, (total, task) => total + task.delayMinutes());
  }

  double get _rangeTotalFine => _rangeDelayMinutes * _rateValue;

  int get _rangeDelayedTaskCount {
    return widget.tasks
        .where(_isInRange)
        .where((task) => task.delayMinutes() > 0)
        .length;
  }

  String get _rangeLabel {
    switch (_range) {
      case FineRange.all:
        return 'All Time';
      case FineRange.week:
        return 'This Week';
      case FineRange.month:
        final now = DateTime.now();
        if (_selectedMonth.year == now.year &&
            _selectedMonth.month == now.month) {
          return 'This Month';
        }
        return DateFormat('MMM yyyy').format(_selectedMonth);
      case FineRange.custom:
        final range = _customRange;
        if (range == null) return 'Custom Range';
        final start = DateFormat.MMMd().format(range.start);
        final end = DateFormat.MMMd().format(range.end);
        return '$start – $end';
    }
  }

  DateTime _allTimeStart() {
    final tasks = widget.tasks;
    final now = DateTime.now();
    if (tasks.isEmpty) return DateTime(now.year, now.month, now.day);
    DateTime earliest = tasks.first.createdAt;
    for (final task in tasks) {
      if (task.createdAt.isBefore(earliest)) {
        earliest = task.createdAt;
      }
    }
    return DateTime(earliest.year, earliest.month, earliest.day);
  }

  DateTime _installMonth() {
    final start = _allTimeStart();
    return DateTime(start.year, start.month);
  }

  Future<void> _pickMonth() async {
    final picked = await showDialog<DateTime>(
      context: context,
      builder: (_) => _MonthPickerDialog(
        initial: _selectedMonth,
        earliest: _installMonth(),
      ),
    );
    if (picked != null) {
      setState(() {
        _selectedMonth = picked;
        _range = FineRange.month;
      });
    }
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final earliestTask = _allTimeStart();
    final fallback = today.subtract(const Duration(days: 365));
    final firstDate =
        earliestTask.isBefore(fallback) ? earliestTask : fallback;
    final lastDate = today;
    final existing = _customRange;
    final defaultStart = today.subtract(const Duration(days: 6));

    final startDate = await showDatePicker(
      context: context,
      initialDate:
          _clampDate(existing?.start ?? defaultStart, firstDate, lastDate),
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: 'Select start date',
    );
    if (startDate == null || !mounted) return;

    final startDay =
        DateTime(startDate.year, startDate.month, startDate.day);

    final endDate = await showDatePicker(
      context: context,
      initialDate: _clampDate(existing?.end ?? today, startDay, lastDate),
      firstDate: startDay,
      lastDate: lastDate,
      helpText: 'Select end date',
    );
    if (endDate == null || !mounted) return;

    final endDay = DateTime(endDate.year, endDate.month, endDate.day);

    setState(() {
      _customRange = DateTimeRange(start: startDay, end: endDay);
      _range = FineRange.custom;
    });
  }

  DateTime _clampDate(DateTime d, DateTime min, DateTime max) {
    if (d.isBefore(min)) return min;
    if (d.isAfter(max)) return max;
    return d;
  }

  void _save() {
    final value = _rateValue;
    if (value < 0) return;
    final updated = FineSettings(
      ratePerMinute: value,
      currencyCode: _currencyCode,
      currencySymbol: _currencySymbol,
    );
    final onSave = widget.onSave;
    if (onSave != null) {
      onSave(updated);
    } else {
      Navigator.of(context).pop(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 700;
        return _buildContent(wide: wide);
      },
    );
  }

  ({List<double> paid, List<double> unpaid}) _dailyFines({
    required DateTime startDay,
    required int dayCount,
  }) {
    final paid = List<double>.filled(dayCount, 0);
    final unpaid = List<double>.filled(dayCount, 0);
    final now = DateTime.now();
    for (final task in widget.tasks) {
      final deadline = task.deadlineAt;
      if (deadline == null) continue;
      final endRange = task.completedAt ?? now;
      if (!endRange.isAfter(deadline)) continue;
      for (var i = 0; i < dayCount; i++) {
        final dayStart = DateTime(
          startDay.year,
          startDay.month,
          startDay.day + i,
        );
        final dayEnd = dayStart.add(const Duration(days: 1));
        final overlapStart =
            deadline.isAfter(dayStart) ? deadline : dayStart;
        final overlapEnd = endRange.isBefore(dayEnd) ? endRange : dayEnd;
        if (overlapEnd.isAfter(overlapStart)) {
          final minutes = overlapEnd.difference(overlapStart).inMinutes;
          final fine = minutes * _rateValue;
          final key = FinePaymentStorage.dayKey(dayStart);
          if (widget.finePayments[key] == true) {
            paid[i] += fine;
          } else {
            unpaid[i] += fine;
          }
        }
      }
    }
    return (paid: paid, unpaid: unpaid);
  }

  ({List<DateTime> dates, List<double> paid, List<double> unpaid})
      _trendSeries() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    const empty = (
      dates: <DateTime>[],
      paid: <double>[],
      unpaid: <double>[],
    );

    switch (_range) {
      case FineRange.all:
        final start = _allTimeStart();
        final endExclusive = today.add(const Duration(days: 1));
        final dayCount = endExclusive.difference(start).inDays;
        if (dayCount <= 0) return empty;
        final fines = _dailyFines(startDay: start, dayCount: dayCount);
        return (
          dates: List.generate(
            dayCount,
            (i) => DateTime(start.year, start.month, start.day + i),
          ),
          paid: fines.paid,
          unpaid: fines.unpaid,
        );
      case FineRange.week:
        final weekStart = today.subtract(Duration(days: today.weekday - 1));
        final endExclusive = today.add(const Duration(days: 1));
        final dayCount = endExclusive.difference(weekStart).inDays;
        final fines = _dailyFines(startDay: weekStart, dayCount: dayCount);
        return (
          dates: List.generate(
            dayCount,
            (i) => DateTime(
                weekStart.year, weekStart.month, weekStart.day + i),
          ),
          paid: fines.paid,
          unpaid: fines.unpaid,
        );
      case FineRange.month:
        final start = DateTime(_selectedMonth.year, _selectedMonth.month, 1);
        final isCurrent = _selectedMonth.year == now.year &&
            _selectedMonth.month == now.month;
        final monthEndExclusive =
            DateTime(_selectedMonth.year, _selectedMonth.month + 1, 1);
        final cutoffExclusive = isCurrent
            ? today.add(const Duration(days: 1))
            : monthEndExclusive;
        final dayCount = cutoffExclusive.difference(start).inDays;
        final fines = _dailyFines(startDay: start, dayCount: dayCount);
        return (
          dates: List.generate(
            dayCount,
            (i) => DateTime(start.year, start.month, start.day + i),
          ),
          paid: fines.paid,
          unpaid: fines.unpaid,
        );
      case FineRange.custom:
        final range = _customRange;
        if (range == null) return empty;
        final start =
            DateTime(range.start.year, range.start.month, range.start.day);
        final pickedEnd =
            DateTime(range.end.year, range.end.month, range.end.day);
        final effectiveEnd = pickedEnd.isAfter(today) ? today : pickedEnd;
        final endExclusive = effectiveEnd.add(const Duration(days: 1));
        final dayCount = endExclusive.difference(start).inDays;
        if (dayCount <= 0) return empty;
        final fines = _dailyFines(startDay: start, dayCount: dayCount);
        return (
          dates: List.generate(
            dayCount,
            (i) => DateTime(start.year, start.month, start.day + i),
          ),
          paid: fines.paid,
          unpaid: fines.unpaid,
        );
    }
  }

  Widget _buildContent({required bool wide}) {
    final trend = _trendSeries();
    final fmt = NumberFormat.decimalPattern();
    final statCards = <Widget>[
      _StatCard(
        label: 'TOTAL FINE',
        value: fmt.format(_rangeTotalFine.round()),
        iconBg: const Color(0xFFFFE4E6),
        iconFg: const Color(0xFFE11D48),
        iconText: _currencySymbol,
      ),
      _StatCard(
        label: 'TOTAL DELAYED MINUTES',
        value: fmt.format(_rangeDelayMinutes),
        unit: 'min',
        unitColor: const Color(0xFF2563EB),
        iconBg: const Color(0xFFDBEAFE),
        iconFg: const Color(0xFF2563EB),
        icon: Icons.access_time,
      ),
      _StatCard(
        label: 'ACTIVE DELAYED TASKS',
        value: '$_rangeDelayedTaskCount',
        subtitle: _rangeDelayedTaskCount == 1
            ? 'task in grace period'
            : 'tasks in grace period',
        iconBg: const Color(0xFFFFEDD5),
        iconFg: const Color(0xFFEA580C),
        icon: Icons.warning_amber_rounded,
      ),
    ];
    final settingsCard = _SettingsCard(
      currencies: _currencies,
      currencyCode: _currencyCode,
      currencySymbol: _currencySymbol,
      rate: _rate,
      onCurrencyChanged: _changeCurrency,
      onRateChanged: () => setState(() {}),
      onSave: _save,
    );
    final trendCard = _FineTrendCard(
      dates: trend.dates,
      paidValues: trend.paid,
      unpaidValues: trend.unpaid,
      currencySymbol: _currencySymbol,
      currencyCode: _currencyCode,
      range: _range,
      onRangeChanged: (r) {
        if (r == FineRange.custom) {
          _pickCustomRange();
        } else {
          setState(() => _range = r);
        }
      },
    );

    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 40 : 16, 4, wide ? 40 : 16, 40),
      children: [
        _PageHeader(
          wide: wide,
          rangeLabel: _rangeLabel,
          onTapAction: switch (_range) {
            FineRange.month => _pickMonth,
            FineRange.custom => _pickCustomRange,
            FineRange.week || FineRange.all => null,
          },
        ),
        const SizedBox(height: 24),
        if (wide) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 7,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: statCards[0]),
                          const SizedBox(width: 16),
                          Expanded(child: statCards[1]),
                          const SizedBox(width: 16),
                          Expanded(child: statCards[2]),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    trendCard,
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Expanded(flex: 4, child: settingsCard),
            ],
          ),
        ] else ...[
          Column(
            children: [
              for (var i = 0; i < statCards.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                statCards[i],
              ],
            ],
          ),
          const SizedBox(height: 22),
          trendCard,
          const SizedBox(height: 20),
          settingsCard,
        ],
        const SizedBox(height: 28),
        _DelayedTasksCard(
          tasks: _delayedTasks,
          currencySymbol: _currencySymbol,
          rateValue: _rateValue,
        ),
      ],
    );
  }

  void _changeCurrency(String? value) {
    if (value == null) return;
    final currency = _currencies.firstWhere(
      (c) => c.$1 == value,
      orElse: () => _currencies.first,
    );
    setState(() {
      _currencyCode = currency.$1;
      _currencySymbol = currency.$2;
    });
  }
}

class _PageHeader extends StatelessWidget {
  final bool wide;
  final String rangeLabel;
  final VoidCallback? onTapAction;

  const _PageHeader({
    required this.wide,
    required this.rangeLabel,
    this.onTapAction,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Fine Tracking',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 36,
            fontWeight: FontWeight.w800,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Monitor productivity through financial accountability.',
          style: TextStyle(
            color: palette.textMuted,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
    final tap = onTapAction;
    final action = tap == null
        ? null
        : _HeaderButton(
            icon: Icons.calendar_today_outlined,
            label: rangeLabel,
            onTap: tap,
          );

    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: titleBlock),
          if (action != null) action,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        titleBlock,
        if (action != null) ...[
          const SizedBox(height: 12),
          action,
        ],
      ],
    );
  }
}

class _HeaderButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _HeaderButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.subtleSurface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: palette.textPrimary),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final String? unit;
  final Color? unitColor;
  final String? subtitle;
  final Color iconBg;
  final Color iconFg;
  final IconData? icon;
  final String? iconText;

  const _StatCard({
    required this.label,
    required this.value,
    this.unit,
    this.unitColor,
    this.subtitle,
    required this.iconBg,
    required this.iconFg,
    this.icon,
    this.iconText,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.cardBorder),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                    ),
                  ),
                ),
              ),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: icon != null
                    ? Icon(icon, color: iconFg, size: 18)
                    : Text(
                        iconText ?? '',
                        style: TextStyle(
                          color: iconFg,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
              if (unit != null) ...[
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    unit!,
                    style: TextStyle(
                      color: unitColor ?? palette.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              if (subtitle != null) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      subtitle!,
                      style: TextStyle(
                        color: palette.textMuted,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<(String, String)> currencies;
  final String currencyCode;
  final String currencySymbol;
  final TextEditingController rate;
  final ValueChanged<String?> onCurrencyChanged;
  final VoidCallback onRateChanged;
  final VoidCallback onSave;

  const _SettingsCard({
    required this.currencies,
    required this.currencyCode,
    required this.currencySymbol,
    required this.rate,
    required this.onCurrencyChanged,
    required this.onRateChanged,
    required this.onSave,
  });

  String _currencyName(String code) {
    switch (code) {
      case 'AED':
        return 'UAE Dirham';
      case 'AUD':
        return 'Australian Dollar';
      case 'BRL':
        return 'Brazilian Real';
      case 'CAD':
        return 'Canadian Dollar';
      case 'CHF':
        return 'Swiss Franc';
      case 'CNY':
        return 'Chinese Yuan';
      case 'DKK':
        return 'Danish Krone';
      case 'EUR':
        return 'Euro';
      case 'GBP':
        return 'British Pound';
      case 'HKD':
        return 'Hong Kong Dollar';
      case 'IDR':
        return 'Indonesian Rupiah';
      case 'ILS':
        return 'Israeli Shekel';
      case 'INR':
        return 'Indian Rupee';
      case 'JPY':
        return 'Japanese Yen';
      case 'KRW':
        return 'South Korean Won';
      case 'MXN':
        return 'Mexican Peso';
      case 'NOK':
        return 'Norwegian Krone';
      case 'NZD':
        return 'New Zealand Dollar';
      case 'PLN':
        return 'Polish Zloty';
      case 'RUB':
        return 'Russian Ruble';
      case 'SAR':
        return 'Saudi Riyal';
      case 'SEK':
        return 'Swedish Krona';
      case 'SGD':
        return 'Singapore Dollar';
      case 'THB':
        return 'Thai Baht';
      case 'USD':
        return 'US Dollar';
      default:
        return code;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final settingsBg = isDark ? const Color(0xFF1E3A8A) : palette.accent;
    final fillColor = Color.alphaBlend(
      Colors.black.withValues(alpha: 0.22),
      settingsBg,
    );
    final borderColor = Color.alphaBlend(
      Colors.white.withValues(alpha: 0.55),
      settingsBg,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(28, 56, 28, 56),
      decoration: BoxDecoration(
        color: settingsBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.settings_outlined, color: Colors.white, size: 22),
              const SizedBox(width: 10),
              const Text(
                'Fine Settings',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 30),
          const Text(
            'Fine Rate per Minute',
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: TextFormField(
                  controller: rate,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: _fieldDecoration(
                    fillColor: fillColor,
                    borderColor: borderColor,
                    currencySymbol: currencySymbol,
                  ),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [_FineRateFormatter()],
                  onChanged: (_) => onRateChanged(),
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                '/ min',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const Text(
            'Default Currency',
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          DropdownMenu<String>(
            initialSelection: currencyCode,
            expandedInsets: EdgeInsets.zero,
            menuHeight: 280,
            requestFocusOnTap: false,
            enableSearch: false,
            textStyle: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
            trailingIcon: const Icon(
              Icons.arrow_drop_down,
              color: Colors.white,
            ),
            selectedTrailingIcon: const Icon(
              Icons.arrow_drop_up,
              color: Colors.white,
            ),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: fillColor,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: borderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Colors.white, width: 1.5),
              ),
            ),
            menuStyle: MenuStyle(
              backgroundColor: WidgetStatePropertyAll(settingsBg),
              surfaceTintColor:
                  const WidgetStatePropertyAll(Colors.transparent),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: borderColor),
                ),
              ),
            ),
            dropdownMenuEntries: currencies
                .map(
                  (c) => DropdownMenuEntry<String>(
                    value: c.$1,
                    label: '${_currencyName(c.$1)} (${c.$1})',
                    style: ButtonStyle(
                      foregroundColor:
                          const WidgetStatePropertyAll(Colors.white),
                      backgroundColor:
                          const WidgetStatePropertyAll(Colors.transparent),
                      overlayColor: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.hovered)) {
                          return Colors.white.withValues(alpha: 0.1);
                        }
                        if (states.contains(WidgetState.pressed)) {
                          return Colors.white.withValues(alpha: 0.18);
                        }
                        return null;
                      }),
                      textStyle: const WidgetStatePropertyAll(
                        TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
            onSelected: onCurrencyChanged,
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onSave,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: settingsBg,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                'Apply Configuration',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required Color fillColor,
    required Color borderColor,
    String? currencySymbol,
  }) {
    return InputDecoration(
      prefixIcon: currencySymbol == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: 14, right: 6),
              child: Text(
                currencySymbol,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
      prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
      filled: true,
      fillColor: fillColor,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.white, width: 1.5),
      ),
    );
  }
}

class _DelayedTasksCard extends StatelessWidget {
  final List<Task> tasks;
  final String currencySymbol;
  final double rateValue;

  const _DelayedTasksCard({
    required this.tasks,
    required this.currencySymbol,
    required this.rateValue,
  });

  static const _flex = [
    3, // task name
    2, // delay duration
    2, // accrued fine
    2, // priority
    2, // status
    2, // created at
  ];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return _Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Delayed Tasks',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 20),
          if (tasks.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: palette.subtleSurface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'No delayed tasks yet. Nice work.',
                style: TextStyle(color: palette.textPrimary),
              ),
            )
          else ...[
            _DelayedTasksHeader(flex: _flex),
            Divider(color: palette.cardBorder, height: 1),
            for (var i = 0; i < tasks.length; i++) ...[
              _DelayedTaskRow(
                task: tasks[i],
                currencySymbol: currencySymbol,
                rateValue: rateValue,
                flex: _flex,
              ),
              if (i < tasks.length - 1)
                Divider(color: palette.cardBorder, height: 1),
            ],
          ],
        ],
      ),
    );
  }
}

class _DelayedTasksHeader extends StatelessWidget {
  final List<int> flex;

  const _DelayedTasksHeader({required this.flex});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final style = TextStyle(
      color: palette.textSecondary,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.2,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      child: Row(
        children: [
          Expanded(flex: flex[0], child: Text('TASK NAME', style: style)),
          Expanded(flex: flex[1], child: Text('DELAY DURATION', style: style)),
          Expanded(flex: flex[2], child: Text('ACCRUED FINE', style: style)),
          Expanded(flex: flex[3], child: Text('PRIORITY', style: style)),
          Expanded(flex: flex[4], child: Text('STATUS', style: style)),
          Expanded(flex: flex[5], child: Text('CREATED AT', style: style)),
        ],
      ),
    );
  }
}

class _DelayedTaskRow extends StatelessWidget {
  final Task task;
  final String currencySymbol;
  final double rateValue;
  final List<int> flex;

  const _DelayedTaskRow({
    required this.task,
    required this.currencySymbol,
    required this.rateValue,
    required this.flex,
  });

  String _formatDelay(int minutes) {
    if (minutes < 60) return '$minutes mins';
    final hours = minutes ~/ 60;
    final remaining = minutes % 60;
    if (hours < 24) {
      return remaining == 0 ? '$hours hrs' : '$hours hr $remaining min';
    }
    final days = hours ~/ 24;
    final hrs = hours % 24;
    return hrs == 0 ? '$days days' : '$days d $hrs h';
  }

  ({Color bg, Color fg, String label}) _priorityStyle() {
    switch (task.priority) {
      case TaskPriority.extreme:
        return (
          bg: const Color(0xFFFFE4E6),
          fg: const Color(0xFFB42B1B),
          label: 'EXTREME',
        );
      case TaskPriority.moderate:
        return (
          bg: const Color(0xFFDBEAFE),
          fg: const Color(0xFF1E40AF),
          label: 'MODERATE',
        );
      case TaskPriority.low:
        return (
          bg: const Color(0xFFDCFCE7),
          fg: const Color(0xFF166534),
          label: 'LOW',
        );
    }
  }

  ({Color bg, Color fg, String label}) _statusStyle() {
    if (task.isDone) {
      return (
        bg: const Color(0xFFDCFCE7),
        fg: const Color(0xFF166534),
        label: 'COMPLETED',
      );
    }
    return (
      bg: const Color(0xFFFEE4E2),
      fg: const Color(0xFFB42318),
      label: 'PENDING',
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final delay = task.delayMinutes();
    final fine = delay * rateValue;
    final priority = _priorityStyle();
    final status = _statusStyle();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: flex[0],
            child: Text(
              task.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
          ),
          Expanded(
            flex: flex[1],
            child: Text(
              _formatDelay(delay),
              style: TextStyle(
                color: const Color(0xFFB42318),
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            flex: flex[2],
            child: Text(
              '$currencySymbol${fine.toStringAsFixed(2)}',
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Expanded(
            flex: flex[3],
            child: Align(
              alignment: Alignment.centerLeft,
              child: _Pill(
                bg: priority.bg,
                fg: priority.fg,
                label: priority.label,
              ),
            ),
          ),
          Expanded(
            flex: flex[4],
            child: Align(
              alignment: Alignment.centerLeft,
              child: _Pill(
                bg: status.bg,
                fg: status.fg,
                label: status.label,
              ),
            ),
          ),
          Expanded(
            flex: flex[5],
            child: Text(
              DateFormat('dd/MM/yyyy').format(task.createdAt),
              style: TextStyle(
                color: palette.textMuted,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final Color bg;
  final Color fg;
  final String label;

  const _Pill({required this.bg, required this.fg, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _Surface extends StatelessWidget {
  final Widget child;

  const _Surface({required this.child});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.cardBorder),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _MonthPickerDialog extends StatefulWidget {
  final DateTime initial;
  final DateTime earliest;

  const _MonthPickerDialog({
    required this.initial,
    required this.earliest,
  });

  @override
  State<_MonthPickerDialog> createState() => _MonthPickerDialogState();
}

class _MonthPickerDialogState extends State<_MonthPickerDialog> {
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    _year = widget.initial.year;
    _month = widget.initial.month;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final now = DateTime.now();
    final canGoNextYear = _year < now.year;
    final canGoPrevYear = _year > widget.earliest.year;
    return Dialog(
      backgroundColor: palette.dialogBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: palette.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.chevron_left,
                      color: canGoPrevYear
                          ? palette.textPrimary
                          : palette.textMuted,
                    ),
                    onPressed:
                        canGoPrevYear ? () => setState(() => _year--) : null,
                  ),
                  Text(
                    '$_year',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: palette.textPrimary,
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.chevron_right,
                      color: canGoNextYear
                          ? palette.textPrimary
                          : palette.textMuted,
                    ),
                    onPressed: canGoNextYear
                        ? () => setState(() => _year++)
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 3,
                childAspectRatio: 2.4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: List.generate(12, (i) {
                  final m = i + 1;
                  final selected = m == _month && _year == widget.initial.year;
                  final isCurrent = _year == now.year && m == now.month;
                  final isFuture = _year > now.year ||
                      (_year == now.year && m > now.month);
                  final isBeforeInstall = _year < widget.earliest.year ||
                      (_year == widget.earliest.year &&
                          m < widget.earliest.month);
                  final disabled = isFuture || isBeforeInstall;
                  final bgColor = disabled
                      ? palette.subtleSurface.withValues(alpha: 0.4)
                      : selected
                          ? palette.accent
                          : palette.subtleSurface;
                  final textColor = disabled
                      ? palette.textMuted
                      : selected
                          ? Colors.white
                          : palette.textPrimary;
                  return Material(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: disabled
                          ? null
                          : () => Navigator.of(context)
                              .pop(DateTime(_year, m)),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: isCurrent && !selected
                              ? Border.all(color: palette.accent, width: 1.4)
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          DateFormat.MMM().format(DateTime(2020, m)),
                          style: TextStyle(
                            color: textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _FineTrendCard extends StatelessWidget {
  final List<DateTime> dates;
  final List<double> paidValues;
  final List<double> unpaidValues;
  final String currencySymbol;
  final String currencyCode;
  final FineRange range;
  final ValueChanged<FineRange> onRangeChanged;

  const _FineTrendCard({
    required this.dates,
    required this.paidValues,
    required this.unpaidValues,
    required this.currencySymbol,
    required this.currencyCode,
    required this.range,
    required this.onRangeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    var maxValue = 0.0;
    for (final v in paidValues) {
      if (v > maxValue) maxValue = v;
    }
    for (final v in unpaidValues) {
      if (v > maxValue) maxValue = v;
    }
    final hasData = maxValue > 0;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final paidColor = isDark ? palette.accent : palette.accentDeep;
    const unpaidColor = Color(0xFFF59E0B);
    final title = switch (range) {
      FineRange.all => 'All Time Trend',
      FineRange.week => 'This Week Trend',
      FineRange.month => 'This Month Trend',
      FineRange.custom => 'Custom Range Trend',
    };
    return _Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 12),
              _RangeToggle(range: range, onChanged: onRangeChanged),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _LegendDot(
                color: paidColor,
                label: 'Paid ($currencyCode)',
              ),
              _LegendDot(
                color: unpaidColor,
                label: 'Unpaid ($currencyCode)',
              ),
            ],
          ),
          const SizedBox(height: 22),
          if (hasData)
            _LineTrendChart(
              dates: dates,
              paidValues: paidValues,
              unpaidValues: unpaidValues,
              maxValue: maxValue,
              currencySymbol: currencySymbol,
              paidColor: paidColor,
              unpaidColor: unpaidColor,
              palette: palette,
              range: range,
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 240),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.show_chart,
                      color: palette.textMuted,
                      size: 36,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      switch (range) {
                        FineRange.all =>
                          'No fines yet. Keep it up.',
                        FineRange.week =>
                          'No fines this week. Keep it up.',
                        FineRange.month =>
                          'No fines this month. Keep it up.',
                        FineRange.custom =>
                          'No fines in this range. Keep it up.',
                      },
                      style: TextStyle(
                        color: palette.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RangeToggle extends StatelessWidget {
  final FineRange range;
  final ValueChanged<FineRange> onChanged;

  const _RangeToggle({required this.range, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.subtleSurface,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _RangePill(
            label: 'Week',
            selected: range == FineRange.week,
            onTap: () => onChanged(FineRange.week),
          ),
          _RangePill(
            label: 'Month',
            selected: range == FineRange.month,
            onTap: () => onChanged(FineRange.month),
          ),
          _RangePill(
            label: 'All',
            selected: range == FineRange.all,
            onTap: () => onChanged(FineRange.all),
          ),
          _RangePill(
            label: 'Custom',
            selected: range == FineRange.custom,
            onTap: () => onChanged(FineRange.custom),
          ),
        ],
      ),
    );
  }
}

class _RangePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RangePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: selected ? palette.accent : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : palette.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            color: palette.textSecondary,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}

class _LineTrendChart extends StatelessWidget {
  final List<DateTime> dates;
  final List<double> paidValues;
  final List<double> unpaidValues;
  final double maxValue;
  final String currencySymbol;
  final Color paidColor;
  final Color unpaidColor;
  final AppPalette palette;
  final FineRange range;

  const _LineTrendChart({
    required this.dates,
    required this.paidValues,
    required this.unpaidValues,
    required this.maxValue,
    required this.currencySymbol,
    required this.paidColor,
    required this.unpaidColor,
    required this.palette,
    required this.range,
  });

  String _formatAxis(double value) {
    if (value >= 1000) {
      final k = value / 1000;
      final str = k % 1 == 0 ? k.toStringAsFixed(0) : k.toStringAsFixed(1);
      return '$currencySymbol${str}k';
    }
    return '$currencySymbol${value.toStringAsFixed(0)}';
  }

  List<int> _xLabelIndices() {
    final n = dates.length;
    if (n == 0) return const [];
    if (n <= 8) return List.generate(n, (i) => i);
    final indices = <int>{0, n - 1};
    const target = 6;
    for (var k = 1; k < target - 1; k++) {
      indices.add((k * (n - 1) / (target - 1)).round());
    }
    final list = indices.toList()..sort();
    return list;
  }

  String _formatXLabel(DateTime date, int index, int total) {
    switch (range) {
      case FineRange.all:
      case FineRange.custom:
        return DateFormat.MMMd().format(date);
      case FineRange.month:
        return '${date.day}';
      case FineRange.week:
        return DateFormat.E().format(date);
    }
  }

  @override
  Widget build(BuildContext context) {
    const double chartHeight = 150;
    const double dayLabelGap = 10;
    const double xLabelHeight = 18;
    const double yAxisWidth = 56;
    final yAxisSteps = [1.0, 0.75, 0.5, 0.25, 0.0];
    final labelIndexSet = _xLabelIndices().toSet();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: yAxisWidth,
          height: chartHeight,
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: yAxisSteps
                  .map(
                    (step) => Text(
                      _formatAxis(maxValue * step),
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: chartHeight,
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(
                    'trend-${range.name}-${dates.length}-$maxValue',
                  ),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.easeOutCubic,
                  tween: Tween(begin: 0, end: 1),
                  builder: (context, t, _) {
                    return CustomPaint(
                      painter: _LineChartPainter(
                        series: [
                          (values: paidValues, color: paidColor),
                          (values: unpaidValues, color: unpaidColor),
                        ],
                        maxValue: maxValue,
                        progress: t,
                        gridColor: palette.cardBorder,
                        showDots: dates.length <= 10,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: dayLabelGap),
              SizedBox(
                height: xLabelHeight,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    double xPos(int i) {
                      if (dates.length <= 1) return width / 2;
                      return width * (i + 0.5) / dates.length;
                    }
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (final i in labelIndexSet)
                          Positioned(
                            left: xPos(i) - 30,
                            width: 60,
                            top: 0,
                            child: Center(
                              child: Text(
                                _formatXLabel(
                                  dates[i],
                                  i,
                                  dates.length,
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.textMuted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FineRateFormatter extends TextInputFormatter {
  static final _pattern = RegExp(r'^\d{0,4}(\.\d{0,2})?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;
    if (_pattern.hasMatch(newValue.text)) return newValue;
    return oldValue;
  }
}

typedef _ChartSeries = ({List<double> values, Color color});

class _LineChartPainter extends CustomPainter {
  final List<_ChartSeries> series;
  final double maxValue;
  final double progress;
  final Color gridColor;
  final bool showDots;

  _LineChartPainter({
    required this.series,
    required this.maxValue,
    required this.progress,
    required this.gridColor,
    required this.showDots,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty || maxValue <= 0) return;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.0;
    for (var i = 0; i < 5; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    for (final s in series) {
      _paintSeries(canvas, size, s.values, s.color);
    }
  }

  void _paintSeries(
    Canvas canvas,
    Size size,
    List<double> values,
    Color color,
  ) {
    if (values.isEmpty) return;

    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = size.width * (i + 0.5) / values.length;
      final ratio = (values[i] / maxValue).clamp(0.0, 1.0);
      final y = size.height * (1 - ratio);
      points.add(Offset(x, y));
    }

    final totalSegments = points.length - 1;
    final visiblePoints = <Offset>[];
    if (totalSegments <= 0) {
      visiblePoints.add(points.first);
    } else {
      final progressedDistance = totalSegments * progress;
      final fullSegments = progressedDistance.floor();
      final partial = progressedDistance - fullSegments;
      for (var i = 0; i <= fullSegments && i < points.length; i++) {
        visiblePoints.add(points[i]);
      }
      if (fullSegments < totalSegments && partial > 0) {
        final a = points[fullSegments];
        final b = points[fullSegments + 1];
        visiblePoints.add(
          Offset(
            a.dx + (b.dx - a.dx) * partial,
            a.dy + (b.dy - a.dy) * partial,
          ),
        );
      }
    }

    if (visiblePoints.length >= 2) {
      final fillPath = Path()
        ..moveTo(visiblePoints.first.dx, size.height)
        ..lineTo(visiblePoints.first.dx, visiblePoints.first.dy);
      _addSmoothSegments(fillPath, visiblePoints);
      fillPath.lineTo(visiblePoints.last.dx, size.height);
      fillPath.close();
      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.30),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      canvas.drawPath(fillPath, fillPaint);

      final linePaint = Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final linePath = Path()
        ..moveTo(visiblePoints.first.dx, visiblePoints.first.dy);
      _addSmoothSegments(linePath, visiblePoints);
      canvas.drawPath(linePath, linePaint);
    }

    if (showDots) {
      final progressedDistance =
          totalSegments <= 0 ? 0 : totalSegments * progress;
      final visibleDotCount =
          (progressedDistance.floor() + 1).clamp(0, points.length);
      final dotFill = Paint()..color = color;
      final dotStroke = Paint()
        ..color = Colors.white
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;
      for (var i = 0; i < visibleDotCount; i++) {
        canvas.drawCircle(points[i], 4.5, dotFill);
        canvas.drawCircle(points[i], 4.5, dotStroke);
      }
    }
  }

  void _addSmoothSegments(Path path, List<Offset> pts) {
    final n = pts.length;
    if (n < 2) return;

    final delta = List<double>.filled(n - 1, 0);
    for (var k = 0; k < n - 1; k++) {
      final h = pts[k + 1].dx - pts[k].dx;
      delta[k] = h == 0 ? 0 : (pts[k + 1].dy - pts[k].dy) / h;
    }

    final m = List<double>.filled(n, 0);
    m[0] = delta[0];
    m[n - 1] = delta[n - 2];
    for (var k = 1; k < n - 1; k++) {
      if (delta[k - 1] * delta[k] <= 0) {
        m[k] = 0;
      } else {
        m[k] = (delta[k - 1] + delta[k]) / 2;
      }
    }

    for (var k = 0; k < n - 1; k++) {
      if (delta[k] == 0) {
        m[k] = 0;
        m[k + 1] = 0;
      } else {
        final a = m[k] / delta[k];
        final b = m[k + 1] / delta[k];
        final s = a * a + b * b;
        if (s > 9) {
          final t = 3 / math.sqrt(s);
          m[k] = t * a * delta[k];
          m[k + 1] = t * b * delta[k];
        }
      }
    }

    for (var k = 0; k < n - 1; k++) {
      final h = pts[k + 1].dx - pts[k].dx;
      final cp1x = pts[k].dx + h / 3;
      final cp1y = pts[k].dy + h * m[k] / 3;
      final cp2x = pts[k + 1].dx - h / 3;
      final cp2y = pts[k + 1].dy - h * m[k + 1] / 3;
      path.cubicTo(cp1x, cp1y, cp2x, cp2y, pts[k + 1].dx, pts[k + 1].dy);
    }
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) {
    if (maxValue != oldDelegate.maxValue ||
        progress != oldDelegate.progress ||
        gridColor != oldDelegate.gridColor ||
        showDots != oldDelegate.showDots ||
        series.length != oldDelegate.series.length) {
      return true;
    }
    for (var i = 0; i < series.length; i++) {
      if (series[i].color != oldDelegate.series[i].color ||
          series[i].values != oldDelegate.series[i].values) {
        return true;
      }
    }
    return false;
  }
}
