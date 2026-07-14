import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:zihin_notu/models/note.dart';
import 'package:flutter/foundation.dart';
import 'dart:io';

class FirebaseService {
  final String _collectionPath = 'notes';

  FirebaseFirestore? get _firestore {
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  /// Fetch notes directly from Firestore once
  Future<List<Note>> getNotesOnce(String userId) async {
    final db = _firestore;
    if (db == null) return [];
    try {
      final snapshot = await db
          .collection(_collectionPath)
          .where('userId', isEqualTo: userId)
          .get();
      final notes = snapshot.docs
          .map((doc) => Note.fromJson({...doc.data(), 'id': doc.id}))
          .toList();
      notes.sort((a, b) {
        if (a.isPinned && !b.isPinned) return -1;
        if (!a.isPinned && b.isPinned) return 1;
        return b.createdAt.compareTo(a.createdAt);
      });
      return notes;
    } catch (e) {
      // Return empty if there's any error (e.g. Firebase not initialized or network error)
      return [];
    }
  }

  /// Add a note to Firestore
  Future<void> addNote(Note note) async {
    final db = _firestore;
    if (db == null) return;
    try {
      await db.collection(_collectionPath).doc(note.id).set(note.toJson());
    } catch (e) {
      // Suppress or handle errors gracefully
    }
  }

  /// Update a note in Firestore
  Future<void> updateNote(Note note) async {
    final db = _firestore;
    if (db == null) return;
    try {
      await db.collection(_collectionPath).doc(note.id).update(note.toJson());
    } catch (e) {
      // Suppress or handle errors gracefully
    }
  }

  /// Delete a note from Firestore
  Future<void> deleteNote(String id) async {
    final db = _firestore;
    if (db == null) return;
    try {
      await db.collection(_collectionPath).doc(id).delete();
    } catch (e) {
      // Suppress or handle errors gracefully
    }
  }

  /// Delete all notes of a user from Firestore
  Future<void> deleteAllNotes(String userId) async {
    final db = _firestore;
    if (db == null) return;
    try {
      final snapshot = await db
          .collection(_collectionPath)
          .where('userId', isEqualTo: userId)
          .get();
      
      if (snapshot.docs.isEmpty) return;

      final batch = db.batch();
      for (var doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    } catch (e) {
      // Suppress or handle errors gracefully
    }
  }

  FirebaseStorage? get _storage {
    try {
      return FirebaseStorage.instance;
    } catch (_) {
      return null;
    }
  }

  /// Upload audio file to Firebase Storage and return its download URL
  Future<String?> uploadAudio(String localPath, String userId) async {
    final storage = _storage;
    if (storage == null) {
      debugPrint('Firebase Storage not initialized');
      return null;
    }

    final file = File(localPath);
    if (!await file.exists()) {
      debugPrint('Audio file does not exist at path: $localPath');
      return null;
    }

    try {
      final fileName = 'audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
      final ref = storage.ref().child('users/$userId/audios/$fileName');
      
      final uploadTask = await ref.putFile(file);
      final downloadUrl = await uploadTask.ref.getDownloadURL();
      return downloadUrl;
    } catch (e) {
      debugPrint('Error uploading audio to Firebase Storage: $e');
      return null;
    }
  }
}
