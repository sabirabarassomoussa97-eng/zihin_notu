import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:zihin_notu/models/note.dart';
import 'package:flutter/foundation.dart';

class StorageService {
  static const String _notesKey = 'notes';
  static const String _userKey = 'user';

  Future<void> saveNotes(String userId, List<Note> notes) async {
    final box = await Hive.openBox<Note>('notes_$userId');
    await box.clear();
    if (notes.isNotEmpty) {
      final Map<String, Note> notesMap = {for (var note in notes) note.id: note};
      await box.putAll(notesMap);
    }
  }

  Future<void> saveNote(String userId, Note note) async {
    final box = await Hive.openBox<Note>('notes_$userId');
    await box.put(note.id, note);
  }

  Future<void> deleteNote(String userId, String noteId) async {
    final box = await Hive.openBox<Note>('notes_$userId');
    await box.delete(noteId);
  }

  Future<void> clearNotes(String userId) async {
    final box = await Hive.openBox<Note>('notes_$userId');
    await box.clear();
  }

  Future<List<Note>> getNotes(String userId) async {
    final box = await Hive.openBox<Note>('notes_$userId');
    
    final prefs = await SharedPreferences.getInstance();
    final oldPrefsKey = '${_notesKey}_$userId';
    final jsonString = prefs.getString(oldPrefsKey);
    
    if (jsonString != null && box.isEmpty) {
      try {
        final List<dynamic> decoded = jsonDecode(jsonString);
        final oldNotes = decoded.map((json) => Note.fromJson(json as Map<String, dynamic>)).toList();
        for (var note in oldNotes) {
          await box.put(note.id, note);
        }
        await prefs.remove(oldPrefsKey);
      } catch (e) {
        debugPrint('Error migrating notes from SharedPreferences to Hive: $e');
      }
    }
    
    return box.values.toList();
  }

  Future<void> saveUser(Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = jsonEncode(user);
    await prefs.setString(_userKey, jsonString);
  }

  Future<Map<String, dynamic>?> getUser() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(_userKey);
    if (jsonString == null) return null;
    return jsonDecode(jsonString) as Map<String, dynamic>;
  }

  Future<void> saveMockUser(Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    final String? existingJson = prefs.getString('registered_users');
    Map<String, dynamic> registered = {};
    if (existingJson != null) {
      try {
        registered = jsonDecode(existingJson) as Map<String, dynamic>;
      } catch (_) {}
    }
    registered[user['email'] as String] = user;
    await prefs.setString('registered_users', jsonEncode(registered));
  }

  Future<Map<String, dynamic>?> getMockUser(String email) async {
    final prefs = await SharedPreferences.getInstance();
    final String? existingJson = prefs.getString('registered_users');
    if (existingJson == null) return null;
    try {
      final registered = jsonDecode(existingJson) as Map<String, dynamic>;
      return registered[email] as Map<String, dynamic>?;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await Hive.close();
    await Hive.deleteFromDisk();
  }

  Future<void> saveThemeMode(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode', mode);
  }

  Future<String> getThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('theme_mode') ?? 'system';
  }
}
