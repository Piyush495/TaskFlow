import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/task.dart';
import '../theme/app_palette.dart';

class AddTaskDialog extends StatefulWidget {
  final Task? existing;

  const AddTaskDialog({super.key, this.existing});

  @override
  State<AddTaskDialog> createState() => _AddTaskDialogState();
}

class _AddTaskDialogState extends State<AddTaskDialog> {
  late TextEditingController _titleController;
  late TextEditingController _descController;
  late TextEditingController _tagController;
  DateTime? _selectedDate;
  TaskPriority _selectedPriority = TaskPriority.moderate;
  late List<String> _tags;
  String? _titleError;
  String? _deadlineError;
  String? _tagError;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.existing?.title ?? '');
    _descController = TextEditingController(
      text: widget.existing?.description ?? '',
    );
    _tagController = TextEditingController();
    _selectedDate = widget.existing?.deadlineAt;
    _selectedPriority = widget.existing?.priority ?? TaskPriority.moderate;
    _tags = List<String>.from(widget.existing?.tags ?? const []);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _tagController.dispose();
    super.dispose();
  }

  void _addTag() {
    final raw = _tagController.text.trim();
    if (raw.isEmpty) return;
    if (!_tags.contains(raw)) {
      setState(() {
        _tags.add(raw);
        _tagController.clear();
        _tagError = null;
      });
    } else {
      setState(() {
        _tagController.clear();
        _tagError = null;
      });
    }
  }

  void _removeTag(String tag) {
    setState(() => _tags.remove(tag));
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initial = _selectedDate != null && !_selectedDate!.isBefore(today)
        ? _selectedDate!
        : now;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: now.add(const Duration(days: 365 * 5)),
    );
    if (date != null) {
      if (!mounted) return;
      final time = await showTimePicker(
        context: context,
        initialTime: _selectedDate != null
            ? TimeOfDay.fromDateTime(_selectedDate!)
            : TimeOfDay.now(),
      );
      if (time != null) {
        final picked = DateTime(
          date.year,
          date.month,
          date.day,
          time.hour,
          time.minute,
        );
        if (picked.isBefore(DateTime.now())) {
          setState(() {
            _deadlineError = 'Deadline can\'t be in the past';
          });
        } else {
          setState(() {
            _selectedDate = picked;
            _deadlineError = null;
          });
        }
      }
    }
  }

  void _onDone() {
    _addTag();
    final title = _titleController.text.trim();
    final missingTitle = title.isEmpty;
    final missingDeadline = _selectedDate == null;
    final pastDeadline =
        _selectedDate != null && _selectedDate!.isBefore(DateTime.now());
    final missingTag = _tags.isEmpty;
    if (missingTitle || missingDeadline || pastDeadline || missingTag) {
      setState(() {
        _titleError = missingTitle ? 'Please enter a task name' : null;
        _deadlineError = missingDeadline
            ? 'Please pick a deadline'
            : (pastDeadline ? 'Deadline can\'t be in the past' : null);
        _tagError = missingTag ? 'Please add at least one tag' : null;
      });
      return;
    }

    final task =
        widget.existing ??
        Task(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          title: '',
        );
    task.title = title;
    task.description = _descController.text.trim();
    task.deadlineAt = _selectedDate;
    task.priority = _selectedPriority;
    task.tags = List<String>.from(_tags);

    Navigator.of(context).pop(task);
  }

  Widget _buildPriorityOption(
    String label,
    Color dotColor,
    TaskPriority priority,
    AppPalette palette,
  ) {
    return InkWell(
      onTap: () => setState(() => _selectedPriority = priority),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(fontSize: 14, color: palette.textPrimary),
          ),
          const SizedBox(width: 4),
          Radio<TaskPriority>(
            value: priority,
            groupValue: _selectedPriority,
            onChanged: (val) {
              if (val != null) setState(() => _selectedPriority = val);
            },
            activeColor: dotColor,
          ),
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required AppPalette palette,
    required String label,
    String? hint,
    EdgeInsets? padding,
    String? errorText,
  }) {
    const errorColor = Color(0xFFD92D20);
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 16,
        color: palette.textPrimary,
      ),
      floatingLabelBehavior: FloatingLabelBehavior.always,
      hintText: hint,
      hintStyle: TextStyle(color: palette.textMuted),
      errorText: errorText,
      errorStyle: const TextStyle(
        color: errorColor,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      contentPadding: padding ??
          const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      filled: true,
      fillColor: palette.cardBg,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: palette.cardBorderStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(
          color: errorText != null ? errorColor : palette.cardBorderStrong,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(
          color: errorText != null ? errorColor : palette.accent,
          width: 1.4,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: errorColor),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: errorColor, width: 1.4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Dialog(
      backgroundColor: palette.dialogBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        width: 700,
        constraints: const BoxConstraints(maxWidth: 700),
        padding: const EdgeInsets.all(32),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IntrinsicWidth(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          widget.existing != null ? 'Edit Task' : 'Add New Task',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: palette.textPrimary,
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          height: 2,
                          color: palette.accent,
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      foregroundColor: palette.textSecondary,
                    ),
                    child: Text(
                      'Go Back',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        decoration: TextDecoration.underline,
                        decorationColor: palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _titleController,
                style: TextStyle(color: palette.textPrimary),
                onChanged: (value) {
                  if (_titleError != null && value.trim().isNotEmpty) {
                    setState(() => _titleError = null);
                  }
                },
                decoration: _fieldDecoration(
                  palette: palette,
                  label: 'Task Name',
                  hint: 'Task Name',
                  errorText: _titleError,
                ),
              ),
              const SizedBox(height: 20),
              InkWell(
                onTap: _pickDate,
                child: InputDecorator(
                  decoration: _fieldDecoration(
                    palette: palette,
                    label: 'Deadline',
                    errorText: _deadlineError,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _selectedDate == null
                            ? 'Deadline'
                            : DateFormat.yMMMd().add_jm().format(
                                _selectedDate!,
                              ),
                        style: TextStyle(
                          color: _selectedDate == null
                              ? palette.textMuted
                              : palette.textPrimary,
                          fontSize: 15,
                        ),
                      ),
                      Icon(
                        Icons.calendar_today_outlined,
                        color: palette.textMuted,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Priority',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _buildPriorityOption(
                    'Extreme',
                    const Color(0xFFF05136),
                    TaskPriority.extreme,
                    palette,
                  ),
                  _buildPriorityOption(
                    'Moderate',
                    const Color(0xFF3B82F6),
                    TaskPriority.moderate,
                    palette,
                  ),
                  _buildPriorityOption(
                    'Low',
                    const Color(0xFF22C55E),
                    TaskPriority.low,
                    palette,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'Tags',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _tagController,
                      style: TextStyle(color: palette.textPrimary),
                      onChanged: (value) {
                        if (_tagError != null && value.trim().isNotEmpty) {
                          setState(() => _tagError = null);
                        }
                      },
                      onSubmitted: (_) => _addTag(),
                      decoration: _fieldDecoration(
                        palette: palette,
                        label: 'Add tag',
                        hint: 'e.g. Work, Personal',
                        errorText: _tagError,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: _addTag,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: palette.softAccentBg,
                      foregroundColor: palette.accent,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                    ),
                    child: const Text(
                      'Add',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              if (_tags.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tag in _tags)
                      _TagChip(
                        label: tag,
                        onRemove: () => _removeTag(tag),
                        palette: palette,
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              TextField(
                controller: _descController,
                maxLines: 5,
                style: TextStyle(color: palette.textPrimary),
                decoration: _fieldDecoration(
                  palette: palette,
                  label: 'Description (Optional)',
                  hint: 'Description',
                  padding: const EdgeInsets.all(16),
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _onDone,
                style: ElevatedButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'Done',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  final String label;
  final VoidCallback onRemove;
  final AppPalette palette;

  const _TagChip({
    required this.label,
    required this.onRemove,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: palette.softAccentBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: palette.textOnAccentSoft,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(width: 4),
          InkWell(
            onTap: onRemove,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(
                Icons.close,
                size: 14,
                color: palette.textOnAccentSoft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}