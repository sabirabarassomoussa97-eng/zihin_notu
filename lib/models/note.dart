class Note {
  final String id;
  final String userId;
  final String title;
  final String content;
  final String category;
  final bool hasReminder;
  final DateTime? reminderDateTime;
  final bool isCompleted;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isPinned;
  final bool isFavorite;
  final List<String> tags;
  final String? audioPath;
  final int? audioDurationMs;

  Note({
    required this.id,
    required this.userId,
    required this.title,
    required this.content,
    required this.category,
    this.hasReminder = false,
    this.reminderDateTime,
    this.isCompleted = false,
    required this.createdAt,
    required this.updatedAt,
    this.isPinned = false,
    this.isFavorite = false,
    this.tags = const [],
    this.audioPath,
    this.audioDurationMs,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'userId': userId,
    'title': title,
    'content': content,
    'category': category,
    'hasReminder': hasReminder,
    'reminderDateTime': reminderDateTime?.toIso8601String(),
    'isCompleted': isCompleted,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'isPinned': isPinned,
    'isFavorite': isFavorite,
    'tags': tags,
    'audioPath': audioPath,
    'audioDurationMs': audioDurationMs,
  };

  factory Note.fromJson(Map<String, dynamic> json) => Note(
    id: json['id'] as String,
    userId: json['userId'] as String,
    title: json['title'] as String,
    content: json['content'] as String,
    category: json['category'] as String,
    hasReminder: json['hasReminder'] as bool? ?? false,
    reminderDateTime: json['reminderDateTime'] != null 
        ? DateTime.parse(json['reminderDateTime'] as String) 
        : null,
    isCompleted: json['isCompleted'] as bool? ?? false,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
    isPinned: json['isPinned'] as bool? ?? false,
    isFavorite: json['isFavorite'] as bool? ?? false,
    tags: json['tags'] != null 
        ? List<String>.from(json['tags'] as List) 
        : const [],
    audioPath: json['audioPath'] as String?,
    audioDurationMs: json['audioDurationMs'] as int?,
  );

  Note copyWith({
    String? id,
    String? userId,
    String? title,
    String? content,
    String? category,
    bool? hasReminder,
    DateTime? reminderDateTime,
    bool? isCompleted,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isPinned,
    bool? isFavorite,
    List<String>? tags,
    String? audioPath,
    int? audioDurationMs,
  }) => Note(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    title: title ?? this.title,
    content: content ?? this.content,
    category: category ?? this.category,
    hasReminder: hasReminder ?? this.hasReminder,
    reminderDateTime: reminderDateTime ?? this.reminderDateTime,
    isCompleted: isCompleted ?? this.isCompleted,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    isPinned: isPinned ?? this.isPinned,
    isFavorite: isFavorite ?? this.isFavorite,
    tags: tags ?? this.tags,
    audioPath: audioPath ?? this.audioPath,
    audioDurationMs: audioDurationMs ?? this.audioDurationMs,
  );
}
