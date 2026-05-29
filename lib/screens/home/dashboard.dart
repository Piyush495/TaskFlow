part of '../home_screen.dart';

String? _firstNameFor(ExtenzyUser? user) {
  if (user == null) return null;
  final raw = user.name ?? user.email;
  if (raw == null) return null;
  final base = raw.contains('@') ? raw.split('@').first : raw;
  final first = base.trim().split(RegExp(r'[\s._-]+')).first.trim();
  if (first.isEmpty) return null;
  return first[0].toUpperCase() + first.substring(1);
}

class _DashboardScreen extends StatelessWidget {
  final List<Task> tasks;
  final FineSettings fineSettings;
  final Map<String, bool> finePayments;
  final Future<void> Function(DateTime day, bool paid) onRecordFinePayment;
  final ValueChanged<Task> onToggleDone;
  final ValueChanged<Task> onEdit;
  final ValueChanged<Task> onDelete;
  final VoidCallback onAddTask;
  final VoidCallback onSeedDemo;
  final bool compact;

  const _DashboardScreen({
    required this.tasks,
    required this.fineSettings,
    required this.finePayments,
    required this.onRecordFinePayment,
    required this.onToggleDone,
    required this.onEdit,
    required this.onDelete,
    required this.onAddTask,
    required this.onSeedDemo,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = todayStart.add(const Duration(days: 1));
    bool isToday(DateTime d) =>
        !d.isBefore(todayStart) && d.isBefore(todayEnd);

    final todaysAll = tasks
        .where((t) => t.deadlineAt != null && isToday(t.deadlineAt!))
        .toList()
      ..sort((a, b) => a.deadlineAt!.compareTo(b.deadlineAt!));
    final todaysDone = todaysAll.where((t) => t.isDone).length;
    final todaysTotal = todaysAll.length;
    final todayPct = todaysTotal == 0 ? 0.0 : todaysDone / todaysTotal;

    var allDoneCount = 0;
    for (final t in tasks) {
      if (t.isDone) allDoneCount++;
    }
    final completionRate =
        tasks.isEmpty ? 0.0 : allDoneCount / tasks.length;

    var doneCount = 0;
    var pendingCount = 0;
    var upcomingCount = 0;
    for (final t in todaysAll) {
      if (t.isDone) {
        doneCount++;
      } else if (t.deadlineAt!.isBefore(now)) {
        pendingCount++;
      } else {
        upcomingCount++;
      }
    }
    final totalCounts = doneCount + pendingCount + upcomingCount;
    final donePct = totalCounts == 0 ? 0.0 : doneCount / totalCounts;
    final pendingPct = totalCounts == 0 ? 0.0 : pendingCount / totalCounts;
    final upcomingPct =
        totalCounts == 0 ? 0.0 : upcomingCount / totalCounts;

    final totalDelayMin =
        tasks.fold<int>(0, (s, t) => s + t.delayMinutes());
    final accruedFine = totalDelayMin * fineSettings.ratePerMinute;
    final delayedTasks = tasks.where((t) => t.delayMinutes() > 0).length;
    final finishedLateToday = tasks.where((t) {
      if (!t.isDone) return false;
      final completedAt = t.completedAt;
      if (completedAt == null || !isToday(completedAt)) return false;
      return t.delayMinutes() > 0;
    }).length;
    final hours = totalDelayMin ~/ 60;
    final mins = totalDelayMin % 60;

    final weekStart =
        todayStart.subtract(Duration(days: now.weekday - 1));
    final weekFinesPaid = List<double>.filled(7, 0);
    final weekFinesUnpaid = List<double>.filled(7, 0);
    for (final task in tasks) {
      final deadline = task.deadlineAt;
      if (deadline == null) continue;
      final endRange = task.completedAt ?? now;
      if (!endRange.isAfter(deadline)) continue;
      for (var i = 0; i < 7; i++) {
        final dayStart = weekStart.add(Duration(days: i));
        final dayEnd = dayStart.add(const Duration(days: 1));
        final overlapStart =
            deadline.isAfter(dayStart) ? deadline : dayStart;
        final overlapEnd =
            endRange.isBefore(dayEnd) ? endRange : dayEnd;
        if (overlapEnd.isAfter(overlapStart)) {
          final m = overlapEnd.difference(overlapStart).inMinutes;
          final fine = m * fineSettings.ratePerMinute;
          final key = FinePaymentStorage.dayKey(dayStart);
          if (finePayments[key] == true) {
            weekFinesPaid[i] += fine;
          } else {
            weekFinesUnpaid[i] += fine;
          }
        }
      }
    }
    final weekFineTotal = weekFinesPaid.fold<double>(0, (s, x) => s + x) +
        weekFinesUnpaid.fold<double>(0, (s, x) => s + x);

    final tagsByLower = <String, String>{};
    for (final t in tasks) {
      for (final tag in t.tags) {
        tagsByLower.putIfAbsent(tag.toLowerCase(), () => tag);
      }
    }
    final tagsList = tagsByLower.values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    final hour = now.hour;
    final greetingPart = hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';
    final user = ExtenzyAuthService.instance.user;
    final firstName = _firstNameFor(user);
    final greetingLine =
        firstName != null ? '$greetingPart, $firstName!' : '$greetingPart!';
    final dateLine =
        '${DateFormat.EEEE().format(now).toUpperCase()} · ${DateFormat.MMMd().format(now).toUpperCase()}';
    final fineFmt = NumberFormat('#,##0.00');

    final yesterdayStart = todayStart.subtract(const Duration(days: 1));
    double yesterdayFine = 0;
    for (final task in tasks) {
      final deadline = task.deadlineAt;
      if (deadline == null) continue;
      final endRange = task.completedAt ?? now;
      if (!endRange.isAfter(deadline)) continue;
      final overlapStart =
          deadline.isAfter(yesterdayStart) ? deadline : yesterdayStart;
      final overlapEnd =
          endRange.isBefore(todayStart) ? endRange : todayStart;
      if (overlapEnd.isAfter(overlapStart)) {
        final minutes = overlapEnd.difference(overlapStart).inMinutes;
        yesterdayFine += minutes * fineSettings.ratePerMinute;
      }
    }
    final yesterdayKey = FinePaymentStorage.dayKey(yesterdayStart);
    final showPaymentPrompt =
        yesterdayFine > 0 && !finePayments.containsKey(yesterdayKey);

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = !compact && constraints.maxWidth >= 900;
        final hPad = compact ? 16.0 : 32.0;

        final c = _V2.of(context);
        final header = Padding(
          padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dashboard',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'A quick read of your week.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: onSeedDemo,
                icon: const Icon(Icons.science_outlined, size: 16),
                label: const Text('Seed demo'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.textPrimary,
                  side: BorderSide(color: c.donutTrack),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  textStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        );

        final greeting = _GreetingCard(
          dateLine: dateLine,
          greeting: greetingLine,
          summary:
              '$todaysDone of $todaysTotal tasks closed today, $finishedLateToday finished late',
          progress: todayPct,
          onPlan: onAddTask,
        );

        final statusCard = _StatusDonutsCard(
          done: doneCount,
          pending: pendingCount,
          overdue: upcomingCount,
          donePct: donePct,
          pendingPct: pendingPct,
          overduePct: upcomingPct,
        );

        final statRow = _StatTilesRow(
          fineLabel:
              '${fineSettings.currencySymbol} ${fineFmt.format(accruedFine)}',
          fineSubtitle: delayedTasks == 0
              ? 'No fines today'
              : 'Today · across $delayedTasks task${delayedTasks == 1 ? '' : 's'}',
          delayLabel:
              hours > 0 ? '${hours}h ${mins}m' : '${mins}m',
          delaySubtitle: delayedTasks == 0
              ? 'No active delays'
              : 'Across $delayedTasks active task${delayedTasks == 1 ? '' : 's'}',
          completionLabel: '${(completionRate * 100).round()}%',
          completionSubtitle: 'Last 7 days',
          compact: compact,
        );

        final trendCard = _TrendCard(
          paidValues: weekFinesPaid,
          unpaidValues: weekFinesUnpaid,
          total:
              '${fineSettings.currencySymbol}${fineFmt.format(weekFineTotal)}',
          weekStart: weekStart,
        );

        final focusCard = _FocusCard(
          tasks: todaysAll,
          fineSettings: fineSettings,
          onTap: onEdit,
          onToggleDone: onToggleDone,
        );

        final tagsCard = _TagsCard(tags: tagsList);

        final paymentPrompt = showPaymentPrompt
            ? _PaymentPromptCard(
                amount: yesterdayFine,
                currencySymbol: fineSettings.currencySymbol,
                yesterday: yesterdayStart,
                onYes: () => onRecordFinePayment(yesterdayStart, true),
                onNo: () => onRecordFinePayment(yesterdayStart, false),
              )
            : null;

        if (wide) {
          return Container(
            color: Colors.transparent,
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                header,
                if (paymentPrompt != null) ...[
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: hPad),
                    child: paymentPrompt,
                  ),
                  const SizedBox(height: 16),
                ],
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: hPad),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 7,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            greeting,
                            const SizedBox(height: 20),
                            statRow,
                            const SizedBox(height: 20),
                            focusCard,
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            statusCard,
                            const SizedBox(height: 16),
                            trendCard,
                            const SizedBox(height: 16),
                            tagsCard,
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          );
        }
        return Container(
          color: Colors.transparent,
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              header,
              if (paymentPrompt != null) ...[
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: hPad),
                  child: paymentPrompt,
                ),
                const SizedBox(height: 16),
              ],
              Padding(
                padding: EdgeInsets.symmetric(horizontal: hPad),
                child: greeting,
              ),
              const SizedBox(height: 16),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: hPad),
                child: statusCard,
              ),
              const SizedBox(height: 16),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: hPad),
                child: statRow,
              ),
              const SizedBox(height: 16),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: hPad),
                child: trendCard,
              ),
              const SizedBox(height: 16),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: hPad),
                child: focusCard,
              ),
              const SizedBox(height: 16),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: hPad),
                child: tagsCard,
              ),
              const SizedBox(height: 32),
            ],
          ),
        );
      },
    );
  }
}

class _V2 {
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color donutTrack;
  final Color softBg;
  final Color divider;

  const _V2._(
    this.textPrimary,
    this.textSecondary,
    this.textMuted,
    this.donutTrack,
    this.softBg,
    this.divider,
  );

  static const _V2 _light = _V2._(
    Color(0xFF0F172A),
    Color(0xFF6B7280),
    Color(0xFF9CA3AF),
    Color(0xFFCBD5E1),
    Color(0xFFF4F5F7),
    Color(0xFFF1F2F4),
  );
  static const _V2 _dark = _V2._(
    Color(0xFFE6ECF5),
    Color(0xFFAAB6C8),
    Color(0xFF7C8AA1),
    Color(0xFF334466),
    Color(0xFF1B2842),
    Color(0xFF334466),
  );

  static _V2 of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _dark : _light;
}

BoxDecoration _v2CardDecoration(BuildContext context) {
  final palette = context.palette;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return BoxDecoration(
    color: palette.cardBg,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: palette.cardBorderStrong, width: 1.2),
    boxShadow: [
      BoxShadow(
        color: isDark
            ? Colors.black.withValues(alpha: 0.35)
            : const Color(0x1A0F172A),
        blurRadius: 20,
        offset: const Offset(0, 6),
      ),
    ],
  );
}

class _GreetingCard extends StatelessWidget {
  final String dateLine;
  final String greeting;
  final String summary;
  final double progress;
  final VoidCallback onPlan;

  const _GreetingCard({
    required this.dateLine,
    required this.greeting,
    required this.summary,
    required this.progress,
    required this.onPlan,
  });

  @override
  Widget build(BuildContext context) {
    final c = _V2.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 22, 22, 22),
      decoration: _v2CardDecoration(context),
      child: Row(
        children: [
          SizedBox(
            width: 70,
            height: 70,
            child: CustomPaint(
              painter: _V2DonutPainter(
                progress: progress,
                color: const Color(0xFF10B981),
                trackColor: c.donutTrack,
                strokeWidth: 6,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${(progress * 100).round()}%',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    Text(
                      'Today',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 9,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 22),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  dateLine,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                    color: c.textMuted,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  greeting,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  summary,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: onPlan,
            style: OutlinedButton.styleFrom(
              foregroundColor: c.textPrimary,
              side: BorderSide(color: c.donutTrack),
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Plan tomorrow',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.arrow_forward, size: 14, color: c.textPrimary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusDonutsCard extends StatelessWidget {
  final int done;
  final int pending;
  final int overdue;
  final double donePct;
  final double pendingPct;
  final double overduePct;

  const _StatusDonutsCard({
    required this.done,
    required this.pending,
    required this.overdue,
    required this.donePct,
    required this.pendingPct,
    required this.overduePct,
  });

  @override
  Widget build(BuildContext context) {
    final c = _V2.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: _v2CardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Status',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _MiniDonut(
                    value: done,
                    progress: donePct,
                    color: const Color(0xFF10B981),
                    label: 'Done',
                  ),
                  _MiniDonut(
                    value: pending,
                    progress: pendingPct,
                    color: const Color(0xFFF59E0B),
                    label: 'Pending',
                  ),
                  _MiniDonut(
                    value: overdue,
                    progress: overduePct,
                    color: const Color(0xFF3B82F6),
                    label: 'Upcoming',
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

class _MiniDonut extends StatelessWidget {
  final int value;
  final double progress;
  final Color color;
  final String label;

  const _MiniDonut({
    required this.value,
    required this.progress,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final c = _V2.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 56,
          height: 56,
          child: CustomPaint(
            painter: _V2DonutPainter(
              progress: progress,
              color: color,
              trackColor: c.donutTrack,
              strokeWidth: 5,
            ),
            child: Center(
              child: Text(
                '$value',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: c.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _StatTilesRow extends StatelessWidget {
  final String fineLabel;
  final String fineSubtitle;
  final String delayLabel;
  final String delaySubtitle;
  final String completionLabel;
  final String completionSubtitle;
  final bool compact;

  const _StatTilesRow({
    required this.fineLabel,
    required this.fineSubtitle,
    required this.delayLabel,
    required this.delaySubtitle,
    required this.completionLabel,
    required this.completionSubtitle,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    final tiles = [
      _StatTile(
        label: 'ACCRUED FINE',
        value: fineLabel,
        subtitle: fineSubtitle,
        icon: Icons.payments_outlined,
        accent: const Color(0xFFEF4444),
      ),
      _StatTile(
        label: 'DELAYED MINUTES',
        value: delayLabel,
        subtitle: delaySubtitle,
        icon: Icons.schedule,
        accent: const Color(0xFFF59E0B),
      ),
      _StatTile(
        label: 'COMPLETION RATE',
        value: completionLabel,
        subtitle: completionSubtitle,
        icon: Icons.trending_up,
        accent: const Color(0xFF10B981),
      ),
    ];

    if (compact) {
      return Column(
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            tiles[i],
            if (i < tiles.length - 1) const SizedBox(height: 12),
          ],
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: tiles[0]),
          const SizedBox(width: 12),
          Expanded(child: tiles[1]),
          const SizedBox(width: 12),
          Expanded(child: tiles[2]),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color accent;

  const _StatTile({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final c = _V2.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
      decoration: _v2CardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: c.textMuted,
                  ),
                ),
              ),
              Icon(Icons.show_chart, size: 16, color: accent),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            value,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: c.textPrimary,
              height: 1.0,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: c.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendCard extends StatelessWidget {
  final List<double> paidValues;
  final List<double> unpaidValues;
  final String total;
  final DateTime weekStart;

  static const _paidColor = Color(0xFF8B5CF6);
  static const _unpaidColor = Color(0xFFF97316);

  const _TrendCard({
    required this.paidValues,
    required this.unpaidValues,
    required this.total,
    required this.weekStart,
  });

  @override
  Widget build(BuildContext context) {
    final c = _V2.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: _v2CardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Fine this week',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      total,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _paidColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: const [
                  _TrendLegendDot(color: _paidColor, label: 'Paid'),
                  SizedBox(height: 4),
                  _TrendLegendDot(color: _unpaidColor, label: 'Unpaid'),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 80,
                    child: CustomPaint(
                      painter: _LineChartPainter(
                        series: [
                          (values: paidValues, color: _paidColor),
                          (values: unpaidValues, color: _unpaidColor),
                        ],
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (var i = 0; i < 7; i++)
                        Text(
                          ['M', 'T', 'W', 'T', 'F', 'S', 'S'][
                              (weekStart.add(Duration(days: i)).weekday - 1) %
                                  7],
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: c.textMuted,
                          ),
                        ),
                    ],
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

class _TrendLegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _TrendLegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = _V2.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: c.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _FocusCard extends StatelessWidget {
  final List<Task> tasks;
  final FineSettings fineSettings;
  final ValueChanged<Task> onTap;
  final ValueChanged<Task> onToggleDone;

  const _FocusCard({
    required this.tasks,
    required this.fineSettings,
    required this.onTap,
    required this.onToggleDone,
  });

  @override
  Widget build(BuildContext context) {
    final c = _V2.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
      decoration: _v2CardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Today's focus",
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
              Text(
                tasks.isEmpty
                    ? 'No tasks today'
                    : '${tasks.length} task${tasks.length == 1 ? '' : 's'} · sorted by deadline',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: c.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (tasks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Nothing scheduled for today.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  color: c.textMuted,
                ),
              ),
            )
          else
            for (var i = 0; i < tasks.length; i++)
              _FocusRow(
                task: tasks[i],
                fineSettings: fineSettings,
                isLast: i == tasks.length - 1,
                onTap: () => onTap(tasks[i]),
                onToggleDone: () => onToggleDone(tasks[i]),
              ),
        ],
      ),
    );
  }
}

class _FocusRow extends StatelessWidget {
  final Task task;
  final FineSettings fineSettings;
  final bool isLast;
  final VoidCallback onTap;
  final VoidCallback onToggleDone;

  const _FocusRow({
    required this.task,
    required this.fineSettings,
    required this.isLast,
    required this.onTap,
    required this.onToggleDone,
  });

  Color get _priorityColor {
    switch (task.priority) {
      case TaskPriority.extreme:
        return const Color(0xFFEF4444);
      case TaskPriority.moderate:
        return const Color(0xFFF59E0B);
      case TaskPriority.low:
        return const Color(0xFF10B981);
    }
  }

  String get _priorityLabel {
    switch (task.priority) {
      case TaskPriority.extreme:
        return 'EXTREME';
      case TaskPriority.moderate:
        return 'MODERATE';
      case TaskPriority.low:
        return 'LOW';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _V2.of(context);
    final deadline = task.deadlineAt;
    final delay = task.delayMinutes();
    final fine = delay * fineSettings.ratePerMinute;
    final timeStr = deadline != null
        ? 'Today, ${DateFormat.jm().format(deadline)}'
        : 'No deadline';
    final tag = task.tags.isNotEmpty ? task.tags.first : null;

    final subtitleParts = <String>[timeStr];
    if (delay > 0) {
      subtitleParts.add(
        '+${delay}m · ${fineSettings.currencySymbol}${fine.toStringAsFixed(2)}',
      );
    }
    if (tag != null) {
      subtitleParts.add(tag);
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isLast ? Colors.transparent : c.divider,
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            GestureDetector(
              onTap: onToggleDone,
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: task.isDone
                      ? const Color(0xFF10B981)
                      : Colors.transparent,
                  border: Border.all(
                    color: task.isDone
                        ? const Color(0xFF10B981)
                        : _priorityColor,
                    width: 2,
                  ),
                ),
                child: task.isDone
                    ? const Icon(Icons.check,
                        size: 11, color: Colors.white)
                    : null,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: task.isDone ? c.textMuted : c.textPrimary,
                      decoration: task.isDone
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitleParts.join('  ·  '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: (delay > 0 && !task.isDone)
                          ? const Color(0xFFEF4444)
                          : c.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _priorityColor.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                _priorityLabel,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: _priorityColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TagsCard extends StatelessWidget {
  final List<String> tags;

  const _TagsCard({required this.tags});

  @override
  Widget build(BuildContext context) {
    final c = _V2.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: _v2CardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Tags',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          if (tags.isEmpty)
            Text(
              'No tags yet.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: c.textMuted,
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in tags)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: c.softBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '#$tag',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _PaymentPromptCard extends StatelessWidget {
  final double amount;
  final String currencySymbol;
  final DateTime yesterday;
  final VoidCallback onYes;
  final VoidCallback onNo;

  const _PaymentPromptCard({
    required this.amount,
    required this.currencySymbol,
    required this.yesterday,
    required this.onYes,
    required this.onNo,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final c = _V2.of(context);
    final fmt = NumberFormat('#,##0.00');
    final dateLabel = DateFormat.MMMd().format(yesterday);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: _v2CardDecoration(context).copyWith(
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.55),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFFFF1D6),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.payments_outlined,
                  color: Color(0xFFB45309),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "Did you pay yesterday's fine?",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$dateLabel · $currencySymbol${fmt.format(amount)} owed',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: onNo,
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.textSecondary,
                  side: BorderSide(color: c.donutTrack),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                child: Text(
                  'No, not yet',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: onYes,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                child: Text(
                  'Yes, paid',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _V2DonutPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  _V2DonutPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    this.strokeWidth = 6,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      strokeWidth / 2,
      strokeWidth / 2,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );
    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawArc(rect, 0, 2 * math.pi, false, track);

    if (progress > 0) {
      final p = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        progress.clamp(0.0, 1.0) * 2 * math.pi,
        false,
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _V2DonutPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.trackColor != trackColor ||
      old.strokeWidth != strokeWidth;
}

typedef _TrendSeries = ({List<double> values, Color color});

class _LineChartPainter extends CustomPainter {
  final List<_TrendSeries> series;

  _LineChartPainter({required this.series});

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty) return;
    var maxV = 0.0;
    for (final s in series) {
      for (final v in s.values) {
        if (v > maxV) maxV = v;
      }
    }
    final m = maxV == 0 ? 1.0 : maxV;
    final w = size.width;
    final h = size.height;
    const topPad = 8.0;
    const botPad = 8.0;
    final usable = h - topPad - botPad;

    for (final s in series) {
      _paintSeries(canvas, w, h, topPad, botPad, usable, m, maxV, s);
    }
  }

  void _paintSeries(
    Canvas canvas,
    double w,
    double h,
    double topPad,
    double botPad,
    double usable,
    double m,
    double maxV,
    _TrendSeries s,
  ) {
    final values = s.values;
    final color = s.color;
    if (values.isEmpty) return;

    double xAt(int i) =>
        values.length == 1 ? w / 2 : (i / (values.length - 1)) * w;
    double yAt(int i) => topPad + usable - (values[i] / m) * usable;

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.18),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    final line = Path();
    final fill = Path();
    for (var i = 0; i < values.length; i++) {
      final x = xAt(i);
      final y = yAt(i);
      if (i == 0) {
        line.moveTo(x, y);
        fill.moveTo(x, h - botPad);
        fill.lineTo(x, y);
      } else {
        final prevX = xAt(i - 1);
        final prevY = yAt(i - 1);
        final cpX = (prevX + x) / 2;
        line.cubicTo(cpX, prevY, cpX, y, x, y);
        fill.cubicTo(cpX, prevY, cpX, y, x, y);
      }
    }
    fill.lineTo(xAt(values.length - 1), h - botPad);
    fill.close();

    canvas.drawPath(fill, fillPaint);
    canvas.drawPath(line, stroke);

    final dot = Paint()..color = color;
    final dotInner = Paint()..color = Colors.white;
    for (var i = 0; i < values.length; i++) {
      if (values[i] == maxV && maxV > 0) {
        canvas.drawCircle(Offset(xAt(i), yAt(i)), 3.5, dot);
        canvas.drawCircle(Offset(xAt(i), yAt(i)), 1.5, dotInner);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter old) {
    if (old.series.length != series.length) return true;
    for (var i = 0; i < series.length; i++) {
      if (old.series[i].color != series[i].color ||
          old.series[i].values != series[i].values) {
        return true;
      }
    }
    return false;
  }
}

class _DashboardTaskCard {
  static Color _priorityColor(TaskPriority p) {
    switch (p) {
      case TaskPriority.extreme:
        return const Color(0xFFF05136);
      case TaskPriority.moderate:
        return const Color(0xFF3B82F6);
      case TaskPriority.low:
        return const Color(0xFF22C55E);
    }
  }

  static String _priorityLabel(TaskPriority p) {
    switch (p) {
      case TaskPriority.extreme:
        return 'Extreme';
      case TaskPriority.moderate:
        return 'Moderate';
      case TaskPriority.low:
        return 'Low';
    }
  }

  static (String, Color) _statusFor(Task task) {
    if (task.isDone) {
      return ('Completed', const Color(0xFF16A34A));
    }
    final deadline = task.deadlineAt;
    if (deadline != null && !deadline.isAfter(DateTime.now())) {
      return ('Pending', const Color(0xFF2563EB));
    }
    return ('Deadline Not Reached', const Color(0xFFEF4444));
  }
}

class _DashboardKeyValue extends StatelessWidget {
  final String keyText;
  final String valueText;
  final Color valueColor;

  const _DashboardKeyValue({
    required this.keyText,
    required this.valueText,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          keyText,
          style: TextStyle(
            color: context.palette.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          valueText,
          style: TextStyle(
            color: valueColor,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
