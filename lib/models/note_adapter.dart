import 'package:hive/hive.dart';
import 'package:zihin_notu/models/note.dart';

class NoteAdapter extends TypeAdapter<Note> {
  @override
  final int typeId = 0;

  @override
  Note read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Note(
      id: fields[0] as String,
      userId: fields[1] as String,
      title: fields[2] as String,
      content: fields[3] as String,
      category: fields[4] as String,
      hasReminder: fields[5] as bool? ?? false,
      reminderDateTime: fields[6] != null ? DateTime.parse(fields[6] as String) : null,
      isCompleted: fields[7] as bool? ?? false,
      createdAt: DateTime.parse(fields[8] as String),
      updatedAt: DateTime.parse(fields[9] as String),
      isPinned: fields[10] as bool? ?? false,
      isFavorite: fields[11] as bool? ?? false,
      tags: fields[12] != null ? List<String>.from(fields[12] as List) : const [],
      audioPath: fields[13] as String?,
      audioDurationMs: fields[14] as int?,
    );
  }

  @override
  void write(BinaryWriter writer, Note obj) {
    writer
      ..writeByte(15)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.userId)
      ..writeByte(2)
      ..write(obj.title)
      ..writeByte(3)
      ..write(obj.content)
      ..writeByte(4)
      ..write(obj.category)
      ..writeByte(5)
      ..write(obj.hasReminder)
      ..writeByte(6)
      ..write(obj.reminderDateTime?.toIso8601String())
      ..writeByte(7)
      ..write(obj.isCompleted)
      ..writeByte(8)
      ..write(obj.createdAt.toIso8601String())
      ..writeByte(9)
      ..write(obj.updatedAt.toIso8601String())
      ..writeByte(10)
      ..write(obj.isPinned)
      ..writeByte(11)
      ..write(obj.isFavorite)
      ..writeByte(12)
      ..write(obj.tags)
      ..writeByte(13)
      ..write(obj.audioPath)
      ..writeByte(14)
      ..write(obj.audioDurationMs);
  }
}
