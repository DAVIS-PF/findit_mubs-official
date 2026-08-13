import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/migration_service.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';

class AuthProvider with ChangeNotifier {
  final AuthService _authService = AuthService();
  final MigrationService _migrationService = MigrationService();
  final DatabaseService _dbService = DatabaseService();
  User? _user;
  UserModel? _userModel;
  bool _isLoading = true;
  String? _errorMessage;

  User? get user => _user;
  UserModel? get userModel => _userModel;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  AuthProvider() {
    _initializeAuth();
  }

  void _initializeAuth() {
    Future.delayed(const Duration(seconds: 5), () {
      if (_isLoading) {
        _isLoading = false;
        notifyListeners();
      }
    });
    
    _authService.authStateChanges.listen(
      (User? user) async {
        _user = user;
        if (user != null) {
          try {
            await _migrationService.migrateUserData(user.uid);
            _userModel = await _authService.getUserData(user.uid);
            if (_userModel != null) {
              await _dbService.insertOrUpdateUser(_userModel!);
            }
          } catch (e) {
            _userModel ??= await _dbService.getUser(user.uid);
          }
          // Save FCM token and start listening for notifications
          final notifService = NotificationService();
          await notifService.saveTokenForUser(user.uid);
          notifService.startListeningForUser(user.uid);
        } else {
          _userModel = null;
          NotificationService().stopListening();
        }
        _isLoading = false;
        notifyListeners();
      },
      onError: (_) {
        _isLoading = false;
        notifyListeners();
      },
    );
  }

  // Validate MUBS email domain
  bool _isValidMubsEmail(String email) {
    return email.toLowerCase().endsWith('@mubs.ac.ug');
  }

  // Sign up with email
  Future<bool> signUpWithEmail(
    String email,
    String password,
    String displayName,
  ) async {
    try {
      _errorMessage = null;
      _isLoading = true;
      notifyListeners();

      // Validate MUBS email domain
      if (!_isValidMubsEmail(email)) {
        _errorMessage = 'Only MUBS students can register. Please use your @mubs.ac.ug email address.';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      await _authService.signUpWithEmail(email, password, displayName);
      _isLoading = false;
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      _errorMessage = _getErrorMessage(e.code);
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'An unexpected error occurred';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // Sign in with email
  Future<bool> signInWithEmail(String email, String password) async {
    try {
      _errorMessage = null;
      _isLoading = true;
      notifyListeners();

      await _authService.signInWithEmail(email, password);
      _isLoading = false;
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      _errorMessage = _getErrorMessage(e.code);
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'An unexpected error occurred';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // Sign in with Google
  Future<bool> signInWithGoogle() async {
    try {
      _errorMessage = null;
      _isLoading = true;
      notifyListeners();

      final result = await _authService.signInWithGoogle();
      _isLoading = false;
      notifyListeners();
      return result != null;
    } catch (e) {
      _errorMessage = 'Google sign-in failed';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      NotificationService().stopListening();
      await _authService.signOut();
    } catch (_) {
      // ignore — always clear local state below
    } finally {
      _user = null;
      _userModel = null;
      notifyListeners();
    }
  }

  // Reset password
  Future<bool> resetPassword(String email) async {
    try {
      _errorMessage = null;
      await _authService.resetPassword(email);
      return true;
    } catch (e) {
      _errorMessage = 'Failed to send password reset email';
      notifyListeners();
      return false;
    }
  }

  // Verify email with code
  Future<bool> verifyEmailWithCode(String email, String code) async {
    try {
      _errorMessage = null;
      _isLoading = true;
      notifyListeners();
      
      await _authService.verifyEmailWithCode(email, code);
      
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
  
  // Resend verification code
  Future<String?> resendVerificationCode(String email) async {
    try {
      _errorMessage = null;
      final code = await _authService.resendVerificationCode(email);
      return code;
    } catch (e) {
      _errorMessage = 'Failed to resend verification code';
      notifyListeners();
      return null;
    }
  }

  // Clear error message
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // Get user-friendly error messages
  String _getErrorMessage(String code) {
    switch (code) {
      case 'weak-password':
        return 'The password is too weak';
      case 'email-already-in-use':
        return 'An account already exists for this email';
      case 'user-not-found':
        return 'No user found with this email';
      case 'wrong-password':
        return 'Incorrect password';
      case 'invalid-credential':
        return 'Incorrect email or password';
      case 'invalid-email':
        return 'Invalid email address';
      case 'user-disabled':
        return 'This account has been disabled';
      case 'email-not-verified':
        return 'Please verify your email before logging in. Check your inbox for the verification link.';
      default:
        return 'Authentication failed. Please try again';
    }
  }
}