part of '../home_screen.dart';

class _Workspace extends StatelessWidget {
  final List<Task> tasks;
  final Task? selectedTask;
  final bool showTaskInfo;
  final FineSettings fineSettings;
  final int totalDelayMinutes;
  final ValueChanged<Task> onSelect;
  final VoidCallback onCloseTaskInfo;
  final ValueChanged<Task> onToggleDone;
  final ValueChanged<Task> onEdit;
  final ValueChanged<Task> onDelete;
  final VoidCallback onAddTask;
  final VoidCallback onFinePressed;
  final bool compact;

  const _Workspace({
    required this.tasks,
    required this.selectedTask,
    required this.showTaskInfo,
    required this.fineSettings,
    required this.totalDelayMinutes,
    required this.onSelect,
    required this.onCloseTaskInfo,
    required this.onToggleDone,
    required this.onEdit,
    required this.onDelete,
    required this.onAddTask,
    required this.onFinePressed,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return _EmptyWorkspace(onAddTask: onAddTask);
    }

    final myTasks = _MyTasksContainerCard(
      tasks: tasks,
      selectedTask: selectedTask,
      onAddTask: onAddTask,
      onSelect: onSelect,
      onToggleDone: onToggleDone,
      onEdit: onEdit,
      onDelete: onDelete,
    );

    final detail = selectedTask != null
        ? _TaskDetailPanel(
            task: selectedTask!,
            onEdit: () => onEdit(selectedTask!),
            onDelete: () => onDelete(selectedTask!),
            onToggleDone: () => onToggleDone(selectedTask!),
          )
        : const _TaskInfoPlaceholder();

    if (compact) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          myTasks,
          const SizedBox(height: 22),
          detail,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 6,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(40, 4, 12, 40),
            child: myTasks,
          ),
        ),
        SizedBox(
          width: 460,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 4, 40, 40),
            child: detail,
          ),
        ),
      ],
    );
  }
}

class _MyTasksContainerCard extends StatefulWidget {
  final List<Task> tasks;
  final Task? selectedTask;
  final VoidCallback onAddTask;
  final ValueChanged<Task> onSelect;
  final ValueChanged<Task> onToggleDone;
  final ValueChanged<Task> onEdit;
  final ValueChanged<Task> onDelete;

  const _MyTasksContainerCard({
    required this.tasks,
    required this.selectedTask,
    required this.onAddTask,
    required this.onSelect,
    required this.onToggleDone,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<_MyTasksContainerCard> createState() => _MyTasksContainerCardState();
}

class _MyTasksContainerCardState extends State<_MyTasksContainerCard> {
  bool _showPrevious = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _tagFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesFilters(Task task) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      final inTitle = task.title.toLowerCase().contains(q);
      final inDesc = task.description.toLowerCase().contains(q);
      final inTags = task.tags.any((t) => t.toLowerCase().contains(q));
      if (!inTitle && !inDesc && !inTags) return false;
    }
    if (_tagFilter != null && !task.tags.contains(_tagFilter)) return false;
    return true;
  }

  bool get _filtersActive =>
      _searchQuery.trim().isNotEmpty || _tagFilter != null;

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _tagFilter = null;
    });
  }

  List<_TaskGroup> _groupUpcomingByDate(List<Task> input, DateTime today) {
    final tomorrow = today.add(const Duration(days: 1));

    final withDeadline = <DateTime, List<Task>>{};
    final noDeadline = <Task>[];
    for (final task in input) {
      final deadline = task.deadlineAt;
      if (deadline == null) {
        noDeadline.add(task);
        continue;
      }
      final day = DateTime(deadline.year, deadline.month, deadline.day);
      withDeadline.putIfAbsent(day, () => []).add(task);
    }

    final sortedDays = withDeadline.keys.toList()
      ..sort((a, b) => a.compareTo(b));
    final groups = <_TaskGroup>[];
    for (final day in sortedDays) {
      final list = withDeadline[day]!
        ..sort((a, b) => a.deadlineAt!.compareTo(b.deadlineAt!));
      String label;
      if (day == today) {
        label = 'Today';
      } else if (day == tomorrow) {
        label = 'Tomorrow';
      } else {
        label = DateFormat.yMMMMd().format(day);
      }
      groups.add(_TaskGroup(label: label, day: day, tasks: list));
    }
    if (noDeadline.isNotEmpty) {
      groups.add(_TaskGroup(label: 'No deadline', day: null, tasks: noDeadline));
    }
    return groups;
  }

  List<_TaskGroup> _groupPreviousByWeek(List<Task> input, DateTime today) {
    final thisWeekStart =
        today.subtract(Duration(days: today.weekday - 1));
    final lastWeekStart = thisWeekStart.subtract(const Duration(days: 7));

    final byWeek = <DateTime, List<Task>>{};
    for (final task in input) {
      final d = task.deadlineAt!;
      final day = DateTime(d.year, d.month, d.day);
      final weekStart = day.subtract(Duration(days: day.weekday - 1));
      byWeek.putIfAbsent(weekStart, () => []).add(task);
    }

    final sortedWeeks = byWeek.keys.toList()
      ..sort((a, b) => b.compareTo(a));
    final groups = <_TaskGroup>[];
    for (final week in sortedWeeks) {
      final list = byWeek[week]!
        ..sort((a, b) => b.deadlineAt!.compareTo(a.deadlineAt!));
      String label;
      if (week == thisWeekStart) {
        label = 'Earlier this week';
      } else if (week == lastWeekStart) {
        label = 'Last week';
      } else {
        final weekEnd = week.add(const Duration(days: 6));
        label =
            'Week of ${DateFormat.MMMd().format(week)} – ${DateFormat.MMMd().format(weekEnd)}';
      }
      groups.add(_TaskGroup(label: label, day: week, tasks: list));
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final allTags = <String>{
      for (final t in widget.tasks) ...t.tags,
    }.toList()
      ..sort();
    if (_tagFilter != null && !allTags.contains(_tagFilter)) {
      _tagFilter = null;
    }

    final filtered = widget.tasks.where(_matchesFilters).toList();

    final upcoming = <Task>[];
    final previous = <Task>[];
    for (final task in filtered) {
      final deadline = task.deadlineAt;
      if (deadline == null) {
        upcoming.add(task);
        continue;
      }
      final day = DateTime(deadline.year, deadline.month, deadline.day);
      if (day.isBefore(today)) {
        previous.add(task);
      } else {
        upcoming.add(task);
      }
    }

    final hasAnyPrevious = widget.tasks.any((t) {
      final d = t.deadlineAt;
      if (d == null) return false;
      return DateTime(d.year, d.month, d.day).isBefore(today);
    });

    final upcomingGroups = _groupUpcomingByDate(upcoming, today);
    final previousGroups = _showPrevious
        ? _groupPreviousByWeek(previous, today)
        : <_TaskGroup>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'My Tasks',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: palette.textPrimary,
              ),
            ),
            const Spacer(),
            if (hasAnyPrevious)
              TextButton.icon(
                onPressed: () =>
                    setState(() => _showPrevious = !_showPrevious),
                icon: Icon(
                  _showPrevious ? Icons.visibility_off_outlined : Icons.history,
                  color: palette.textSecondary,
                ),
                label: Text(
                  _showPrevious ? 'Hide previous tasks' : 'Show previous tasks',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: widget.onAddTask,
              icon: Icon(Icons.add, color: palette.accent),
              label: Text(
                'Add task',
                style: TextStyle(
                  color: palette.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        if (widget.tasks.isNotEmpty) ...[
          const SizedBox(height: 14),
          _MyTasksSearchAndTags(
            searchController: _searchController,
            onSearchChanged: (v) => setState(() => _searchQuery = v),
            allTags: allTags,
            tagFilter: _tagFilter,
            onTagChanged: (t) => setState(() => _tagFilter = t),
            filtersActive: _filtersActive,
            onClearFilters: _clearFilters,
            palette: palette,
          ),
        ],
        const SizedBox(height: 20),
        if (_showPrevious && previousGroups.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'Previous Tasks',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: palette.textSecondary,
                letterSpacing: 0.5,
              ),
            ),
          ),
          for (var i = 0; i < previousGroups.length; i++) ...[
            _DateGroupCard(
              group: previousGroups[i],
              selectedTask: widget.selectedTask,
              onSelect: widget.onSelect,
              onToggleDone: widget.onToggleDone,
              onEdit: widget.onEdit,
              onDelete: widget.onDelete,
            ),
            if (i < previousGroups.length - 1) const SizedBox(height: 18),
          ],
          const SizedBox(height: 24),
          Divider(color: palette.cardBorder, height: 1),
          const SizedBox(height: 24),
        ],
        if (upcomingGroups.isEmpty && previousGroups.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                'No tasks yet. Add one to get started.',
                style: TextStyle(color: palette.textMuted, fontSize: 14),
              ),
            ),
          )
        else if (upcomingGroups.isEmpty && _showPrevious)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'No upcoming tasks.',
              style: TextStyle(color: palette.textMuted, fontSize: 14),
            ),
          )
        else
          for (var i = 0; i < upcomingGroups.length; i++) ...[
            _DateGroupCard(
              group: upcomingGroups[i],
              selectedTask: widget.selectedTask,
              onSelect: widget.onSelect,
              onToggleDone: widget.onToggleDone,
              onEdit: widget.onEdit,
              onDelete: widget.onDelete,
            ),
            if (i < upcomingGroups.length - 1) const SizedBox(height: 18),
          ],
      ],
    );
  }
}

class _TaskGroup {
  final String label;
  final DateTime? day;
  final List<Task> tasks;

  const _TaskGroup({
    required this.label,
    required this.day,
    required this.tasks,
  });
}

class _DateGroupCard extends StatelessWidget {
  final _TaskGroup group;
  final Task? selectedTask;
  final ValueChanged<Task> onSelect;
  final ValueChanged<Task> onToggleDone;
  final ValueChanged<Task> onEdit;
  final ValueChanged<Task> onDelete;

  const _DateGroupCard({
    required this.group,
    required this.selectedTask,
    required this.onSelect,
    required this.onToggleDone,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isToday = group.label == 'Today';
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.cardBorder, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: isToday ? palette.accent : palette.textMuted,
                    shape: BoxShape.circle,
                  ),
                ),
                Text(
                  group.label,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: palette.softAccentBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${group.tasks.length}',
                    style: TextStyle(
                      color: palette.textOnAccentSoft,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < group.tasks.length; i++) ...[
            if (i > 0) Divider(height: 1, color: palette.cardBorder),
            _MyTasksListRow(
              task: group.tasks[i],
              selected: group.tasks[i].id == selectedTask?.id,
              isLast: true,
              onTap: () => onSelect(group.tasks[i]),
              onToggleDone: () => onToggleDone(group.tasks[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _MyTasksListRow extends StatelessWidget {
  final Task task;
  final bool selected;
  final bool isLast;
  final VoidCallback onTap;
  final VoidCallback onToggleDone;

  const _MyTasksListRow({
    required this.task,
    required this.selected,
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
    final palette = context.palette;
    final deadline = task.deadlineAt;
    final timeStr = deadline != null
        ? DateFormat('MMM d, h:mm a').format(deadline)
        : 'No deadline';
    final tag = task.tags.isNotEmpty ? task.tags.first : null;
    final delay = task.delayMinutes();

    final subtitleParts = <String>[timeStr];
    if (delay > 0) {
      subtitleParts.add('+${delay}m late');
    }
    if (tag != null) {
      subtitleParts.add(tag);
    }

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.fromLTRB(selected ? 16 : 20, 14, 20, 14),
        decoration: BoxDecoration(
          color: selected ? palette.softAccentBg : Colors.transparent,
          border: Border(
            left: BorderSide(
              color: selected ? palette.accent : Colors.transparent,
              width: selected ? 4 : 0,
            ),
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
                    ? const Icon(Icons.check, size: 11, color: Colors.white)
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
                      color: delay > 0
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
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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

class _MyTasksSearchAndTags extends StatelessWidget {
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final List<String> allTags;
  final String? tagFilter;
  final ValueChanged<String?> onTagChanged;
  final bool filtersActive;
  final VoidCallback onClearFilters;
  final AppPalette palette;

  const _MyTasksSearchAndTags({
    required this.searchController,
    required this.onSearchChanged,
    required this.allTags,
    required this.tagFilter,
    required this.onTagChanged,
    required this.filtersActive,
    required this.onClearFilters,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: searchController,
          onChanged: onSearchChanged,
          style: TextStyle(color: palette.textPrimary),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Search tasks, tags, or descriptions',
            hintStyle: TextStyle(color: palette.textMuted),
            prefixIcon:
                Icon(Icons.search, color: palette.textMuted, size: 20),
            suffixIcon: searchController.text.isEmpty
                ? null
                : IconButton(
                    icon: Icon(Icons.close,
                        size: 18, color: palette.textMuted),
                    onPressed: () {
                      searchController.clear();
                      onSearchChanged('');
                    },
                  ),
            filled: true,
            fillColor: palette.cardBg,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: palette.cardBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: palette.cardBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: palette.accent, width: 1.4),
            ),
          ),
        ),
        if (allTags.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _TagFilterChip(
                label: 'All tags',
                selected: tagFilter == null,
                onTap: () => onTagChanged(null),
                palette: palette,
              ),
              for (final tag in allTags)
                _TagFilterChip(
                  label: tag,
                  selected: tagFilter == tag,
                  onTap: () => onTagChanged(tag),
                  palette: palette,
                  icon: Icons.label_outline,
                ),
              if (filtersActive)
                TextButton.icon(
                  onPressed: onClearFilters,
                  icon: Icon(Icons.close,
                      size: 16, color: palette.textSecondary),
                  label: Text(
                    'Clear',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _TagFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final AppPalette palette;
  final IconData? icon;

  const _TagFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.palette,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final bg = selected ? palette.accent : palette.cardBg;
    final fg = selected ? Colors.white : palette.textPrimary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: palette.cardBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
