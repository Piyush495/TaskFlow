import 'dart:convert';

enum TaskPriority { extreme, moderate, low }

class Task {
  final String id;
  String title;
  String description;
  String? meetingLink;
  DateTime? deadlineAt;
  bool reminderNotified;
  bool deadlinePrompted;
  final DateTime createdAt;
  DateTime? completedAt;
  bool isDone;
  TaskPriority priority;
  List<String> tags;

  Task({
    required this.id,
    required this.title,
    this.description = '',
    this.meetingLink,
    this.deadlineAt,
    this.reminderNotified = false,
    this.deadlinePrompted = false,
    DateTime? createdAt,
    this.completedAt,
    this.isDone = false,
    this.priority = TaskPriority.moderate,
    List<String>? tags,
  })  : createdAt = createdAt ?? DateTime.now(),
        tags = tags ?? <String>[];

  void markDone() {
    isDone = true;
    completedAt = DateTime.now();
  }

  void markUndone() {
    isDone = false;
    completedAt = null;
  }

  int delayMinutes({DateTime? now}) {
    final deadline = deadlineAt;
    if (deadline == null) return 0;
    final end = completedAt ?? now ?? DateTime.now();
    final delay = end.difference(deadline).inMinutes;
    return delay > 0 ? delay : 0;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'meetingLink': meetingLink,
    'deadlineAt': deadlineAt?.toIso8601String(),
    'reminderNotified': reminderNotified,
    'deadlinePrompted': deadlinePrompted,
    'createdAt': createdAt.toIso8601String(),
    'completedAt': completedAt?.toIso8601String(),
    'isDone': isDone,
    'priority': priority.name,
    'tags': tags,
  };

  factory Task.fromJson(Map<String, dynamic> json) => Task(
    id: json['id'] as String,
    title: json['title'] as String,
    description: (json['description'] as String?) ?? '',
    meetingLink: json['meetingLink'] as String?,
    deadlineAt: json['deadlineAt'] == null
        ? null
        : DateTime.parse(json['deadlineAt'] as String),
    reminderNotified: (json['reminderNotified'] as bool?) ?? false,
    deadlinePrompted: (json['deadlinePrompted'] as bool?) ?? false,
    createdAt: DateTime.parse(json['createdAt'] as String),
    completedAt: json['completedAt'] == null
        ? null
        : DateTime.parse(json['completedAt'] as String),
    isDone: (json['isDone'] as bool?) ?? false,
    priority: TaskPriority.values.firstWhere(
      (e) => e.name == (json['priority'] as String?),
      orElse: () => TaskPriority.moderate,
    ),
    tags: (json['tags'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        <String>[],
  );

  static String encodeList(List<Task> tasks) =>
      jsonEncode(tasks.map((t) => t.toJson()).toList());

  static List<Task> decodeList(String raw) {
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => Task.fromJson(e as Map<String, dynamic>)).toList();
  }
}
