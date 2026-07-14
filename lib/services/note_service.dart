import 'package:zihin_notu/models/note.dart';
import 'package:zihin_notu/services/storage_service.dart';
import 'package:zihin_notu/services/firebase_service.dart';

class NoteService {
  final String userId;
  final StorageService _storage = StorageService();
  final FirebaseService _firebase = FirebaseService();
  List<Note> _notes = [];

  NoteService(this.userId);

  Future<void> initialize() async {
    // Load from local storage first for fast startup
    final localNotes = await _storage.getNotes(userId);
    if (localNotes.isNotEmpty) {
      _notes = localNotes;
      _sortNotes();
    }

    // Synchronize with remote Firebase db
    try {
      final remoteNotes = await _firebase.getNotesOnce(userId);
      if (remoteNotes.isNotEmpty) {
        final Map<String, Note> mergedNotes = {for (var note in remoteNotes) note.id: note};
        
        for (var localNote in localNotes) {
          final remoteNote = mergedNotes[localNote.id];
          if (remoteNote == null) {
            // Local note is not on remote. Upload it to Firestore!
            mergedNotes[localNote.id] = localNote;
            await _firebase.addNote(localNote);
          } else {
            // Both exist. Compare updatedAt.
            if (localNote.updatedAt.isAfter(remoteNote.updatedAt)) {
              mergedNotes[localNote.id] = localNote;
              await _firebase.updateNote(localNote);
            }
          }
        }
        _notes = mergedNotes.values.toList();
        _sortNotes();
        await _saveToStorage(); // Update local cache
      } else if (localNotes.isEmpty) {
        await _initializeSampleData();
      } else {
        // remoteNotes is empty, but localNotes is not. Sync local notes to remote!
        for (var localNote in localNotes) {
          await _firebase.addNote(localNote);
        }
      }
    } catch (e) {
      if (localNotes.isEmpty) {
        await _initializeSampleData();
      }
    }
  }

  Future<void> _initializeSampleData() async {
    final now = DateTime.now();
    
    _notes = [
      Note(
        id: 'note_1',
        userId: userId,
        title: 'Flutter Dersi',
        content: 'Widget lifecycle ve State management konularını çalış. Provider pattern öğren.',
        category: 'ders',
        createdAt: now.subtract(const Duration(days: 2)),
        updatedAt: now.subtract(const Duration(days: 2)),
      ),
      Note(
        id: 'note_2',
        userId: userId,
        title: 'Market Alışverişi',
        content: 'Süt, ekmek, yumurta, domates, salatalık, makarna, pirinç almayı unutma!',
        category: 'alisveris',
        hasReminder: true,
        reminderDateTime: now.add(const Duration(hours: 3)),
        createdAt: now.subtract(const Duration(days: 1)),
        updatedAt: now.subtract(const Duration(days: 1)),
      ),
      Note(
        id: 'note_3',
        userId: userId,
        title: 'Proje Toplantısı',
        content: 'Yarın saat 14:00\'te müşteri ile proje sunumu. Presentation hazır olmalı.',
        category: 'toplanti',
        hasReminder: true,
        reminderDateTime: now.add(const Duration(days: 1, hours: -2)),
        createdAt: now.subtract(const Duration(hours: 5)),
        updatedAt: now.subtract(const Duration(hours: 5)),
      ),
      Note(
        id: 'note_4',
        userId: userId,
        title: 'Egzersiz Rutini',
        content: 'Hafta içi her gün sabah 30 dakika koşu. Akşam yoga veya stretching.',
        category: 'kisisel',
        createdAt: now.subtract(const Duration(days: 3)),
        updatedAt: now.subtract(const Duration(days: 3)),
      ),
      Note(
        id: 'note_5',
        userId: userId,
        title: 'Kitap Okuma Listesi',
        content: 'Clean Code - Robert Martin, Atomic Habits - James Clear, Sapiens - Yuval Harari',
        category: 'kisisel',
        createdAt: now.subtract(const Duration(hours: 12)),
        updatedAt: now.subtract(const Duration(hours: 12)),
      ),
    ];

    await _saveToStorage();
  }

  Future<void> _saveToStorage() async {
    await _storage.saveNotes(userId, _notes);
  }

  List<Note> getAllNotes() => List.unmodifiable(_notes);

  List<Note> getNotesByCategory(String category) {
    if (category == 'all') return getAllNotes();
    if (category == 'favorites') return _notes.where((note) => note.isFavorite).toList();
    return _notes.where((note) => note.category == category).toList();
  }

  List<Note> searchNotes(String query) {
    final lowerQuery = query.toLowerCase();
    return _notes.where((note) => 
      note.title.toLowerCase().contains(lowerQuery) || 
      note.content.toLowerCase().contains(lowerQuery)
    ).toList();
  }

  Future<void> addNote(Note note) async {
    _notes.insert(0, note);
    _sortNotes();
    await _storage.saveNote(userId, note);
    await _firebase.addNote(note);
  }

  Future<void> updateNote(Note note) async {
    final index = _notes.indexWhere((n) => n.id == note.id);
    if (index != -1) {
      _notes[index] = note;
      _sortNotes();
      await _storage.saveNote(userId, note);
      await _firebase.updateNote(note);
    }
  }

  Future<void> deleteNote(String noteId) async {
    _notes.removeWhere((note) => note.id == noteId);
    await _storage.deleteNote(userId, noteId);
    await _firebase.deleteNote(noteId);
  }

  Future<void> toggleComplete(String noteId) async {
    final index = _notes.indexWhere((n) => n.id == noteId);
    if (index != -1) {
      _notes[index] = _notes[index].copyWith(
        isCompleted: !_notes[index].isCompleted,
        updatedAt: DateTime.now(),
      );
      _sortNotes();
      await _storage.saveNote(userId, _notes[index]);
      await _firebase.updateNote(_notes[index]);
    }
  }

  Future<void> togglePinned(String noteId) async {
    final index = _notes.indexWhere((n) => n.id == noteId);
    if (index != -1) {
      _notes[index] = _notes[index].copyWith(
        isPinned: !_notes[index].isPinned,
        updatedAt: DateTime.now(),
      );
      _sortNotes();
      await _storage.saveNote(userId, _notes[index]);
      await _firebase.updateNote(_notes[index]);
    }
  }

  Future<void> toggleFavorite(String noteId) async {
    final index = _notes.indexWhere((n) => n.id == noteId);
    if (index != -1) {
      _notes[index] = _notes[index].copyWith(
        isFavorite: !_notes[index].isFavorite,
        updatedAt: DateTime.now(),
      );
      // Sorting by pinned first, then date. Favorite doesn't affect sorting but we save.
      await _storage.saveNote(userId, _notes[index]);
      await _firebase.updateNote(_notes[index]);
    }
  }

  Note? getNoteById(String id) {
    try {
      return _notes.firstWhere((note) => note.id == id);
    } catch (e) {
      return null;
    }
  }

  Future<void> deleteAllNotes() async {
    _notes.clear();
    await _storage.clearNotes(userId);
    await _firebase.deleteAllNotes(userId);
  }

  void _sortNotes() {
    _notes.sort((a, b) {
      if (a.isPinned && !b.isPinned) return -1;
      if (!a.isPinned && b.isPinned) return 1;
      return b.createdAt.compareTo(a.createdAt);
    });
  }
}
