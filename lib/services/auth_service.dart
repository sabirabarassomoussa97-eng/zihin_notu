import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:zihin_notu/models/user.dart';
import 'package:zihin_notu/services/storage_service.dart';
import 'package:flutter/foundation.dart';

class AuthService {
  final fb.FirebaseAuth? _auth = () {
    try {
      return fb.FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }();

  final FirebaseFirestore? _firestore = () {
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }();

  final StorageService _storage = StorageService();

  /// Checks if a user is currently logged in, returning their ID or email.
  Future<String?> getCurrentUserEmail() async {
    final firebaseUser = _auth?.currentUser;
    if (firebaseUser != null) {
      return firebaseUser.email;
    }
    // Fallback to locally saved user
    final localUser = await _storage.getUser();
    if (localUser != null) {
      return localUser['email'] as String?;
    }
    return null;
  }

  /// Retrieves the current logged in user details
  Future<User?> getCurrentUser() async {
    final firebaseUser = _auth?.currentUser;
    if (firebaseUser != null) {
      // First try to read from Firestore (to get latest data)
      final firestore = _firestore;
      if (firestore != null) {
        try {
          final doc = await firestore.collection('users').doc(firebaseUser.uid).get();
          if (doc.exists && doc.data() != null) {
            final user = User.fromJson({...doc.data()!, 'id': firebaseUser.uid});
            await _storage.saveUser(user.toJson());
            return user;
          }
        } catch (e) {
          debugPrint('Failed to get current user from Firestore: $e');
        }
      }
      // If Firestore fails, try reading from active user session in local storage
      final localUser = await _storage.getUser();
      if (localUser != null && localUser['id'] == firebaseUser.uid) {
        return User.fromJson(localUser);
      }
      
      // Fallback: build User from firebaseUser info
      final fallbackUser = User(
        id: firebaseUser.uid,
        name: firebaseUser.displayName ?? firebaseUser.email?.split('@')[0] ?? 'Kullanıcı',
        email: firebaseUser.email ?? '',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      return fallbackUser;
    }

    // Fallback: check active user session in local storage if offline/mock user is saved
    final localUser = await _storage.getUser();
    if (localUser != null) {
      try {
        return User.fromJson(localUser);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  /// Register a new user
  Future<User?> register(String name, String email, String password) async {
    final auth = _auth;
    final firestore = _firestore;

    if (auth != null && firestore != null) {
      try {
        final credential = await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        final fbUser = credential.user;
        if (fbUser != null) {
          try {
            await fbUser.updateDisplayName(name);
          } catch (e) {
            debugPrint('Failed to update display name: $e');
          }

          try {
            await fbUser.sendEmailVerification();
          } catch (e) {
            debugPrint('Failed to send email verification: $e');
          }

          final newUser = User(
            id: fbUser.uid,
            name: name,
            email: email,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          );
          // Save user profile to Firestore
          await firestore.collection('users').doc(fbUser.uid).set(newUser.toJson());
          
          // Sign out immediately so registration does not leave them logged in automatically
          await auth.signOut();
          
          // Save locally as a mock registered user
          await _storage.saveMockUser(newUser.toJson());
          return newUser;
        }
      } catch (e) {
        debugPrint('Firebase registration failed: $e');
        final errorMsg = e.toString().toLowerCase();
        if (errorMsg.contains('email-already-in-use') || 
            errorMsg.contains('invalid-email') || 
            errorMsg.contains('weak-password')) {
          rethrow;
        }
        // Graceful fallback to local mock user if Firebase is unconfigured or blocked
        final newUser = User(
          id: 'mock_uid_${DateTime.now().millisecondsSinceEpoch}',
          name: name,
          email: email,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await _storage.saveMockUser(newUser.toJson());
        return newUser;
      }
    } else {
      // Local mock registration fallback
      final newUser = User(
        id: 'mock_uid_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        email: email,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await _storage.saveMockUser(newUser.toJson());
      return newUser;
    }
    return null;
  }

  /// Log in an existing user
  Future<User?> login(String email, String password) async {
    final auth = _auth;
    final firestore = _firestore;

    if (auth != null && firestore != null) {
      try {
        final credential = await auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        final fbUser = credential.user;
        if (fbUser != null) {
          // Check if email is verified
          if (!fbUser.emailVerified) {
            await auth.signOut();
            throw fb.FirebaseAuthException(
              code: 'email-not-verified',
              message: 'Lütfen e-posta adresinizi doğrulayın.',
            );
          }

          // Attempt to retrieve user details from Firestore
          User? user;
          try {
            final doc = await firestore.collection('users').doc(fbUser.uid).get();
            if (doc.exists && doc.data() != null) {
              user = User.fromJson({...doc.data()!, 'id': fbUser.uid});
            }
          } catch (e) {
            debugPrint('Failed to retrieve user profile from Firestore: $e');
          }
          
          if (user == null) {
            final mockUser = await _storage.getMockUser(email);
            final displayName = (mockUser != null)
                ? mockUser['name'] as String
                : (fbUser.displayName ?? email.split('@')[0]);

            user = User(
              id: fbUser.uid,
              name: displayName,
              email: email,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            );
            try {
              await firestore.collection('users').doc(fbUser.uid).set(user.toJson());
            } catch (e) {
              debugPrint('Failed to create missing user profile in Firestore: $e');
            }
          }

          await _storage.saveUser(user.toJson());
          return user;
        }
      } catch (e) {
        debugPrint('Firebase login failed: $e');
        final errorMsg = e.toString().toLowerCase();
        if (errorMsg.contains('email-not-verified')) {
          rethrow;
        }
        if (errorMsg.contains('invalid-credential') || 
            errorMsg.contains('user-not-found') || 
            errorMsg.contains('wrong-password') || 
            errorMsg.contains('invalid-email')) {
          rethrow;
        }
        // Graceful fallback to local mock user if Firebase is unconfigured or blocked
        final mockUser = await _storage.getMockUser(email);
        if (mockUser != null) {
          final user = User.fromJson(mockUser);
          await _storage.saveUser(user.toJson());
          return user;
        }
        
        final user = User(
          id: 'mock_uid',
          name: email.split('@')[0],
          email: email,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await _storage.saveUser(user.toJson());
        return user;
      }
    } else {
      // Local mock login fallback
      final mockUser = await _storage.getMockUser(email);
      if (mockUser != null) {
        final user = User.fromJson(mockUser);
        await _storage.saveUser(user.toJson());
        return user;
      } else if (email.isNotEmpty && password.length >= 6) {
        final user = User(
          id: 'mock_uid',
          name: email.split('@')[0],
          email: email,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await _storage.saveUser(user.toJson());
        return user;
      } else {
        throw Exception('Invalid email or password');
      }
    }
    return null;
  }

  /// Sign out the user
  Future<void> logout() async {
    try {
      await _auth?.signOut();
    } catch (_) {}
    await _storage.clearAll();
  }

  /// Resends verification email to the user.
  /// Requires email and password to safely authenticate and trigger the email verification.
  Future<void> resendVerificationEmail(String email, String password) async {
    final auth = _auth;
    if (auth != null) {
      final credential = await auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final fbUser = credential.user;
      if (fbUser != null) {
        await fbUser.sendEmailVerification();
        await auth.signOut();
      }
    } else {
      // Local/mock fallback: do nothing since there's no real email service
      debugPrint('Mock mode: Verification email trigger requested for $email');
    }
  }
}

