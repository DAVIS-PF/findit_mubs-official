import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import '../utils/constants.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Generate 6-digit verification code
  String _generateVerificationCode() {
    final random = Random();
    return (100000 + random.nextInt(900000)).toString();
  }
  
  // Store verification code in Firestore
  Future<void> _storeVerificationCode(String email, String code) async {
    final now = DateTime.now();
    final expiresAt = now.add(const Duration(minutes: 2));
    
    await _firestore.collection('verification_codes').doc(email).set({
      'email': email,
      'code': code,
      'createdAt': now,
      'expiresAt': expiresAt,
      'isVerified': false,
    });
  }
  
  // Sign up with email and password
  Future<UserCredential?> signUpWithEmail(
    String email,
    String password,
    String displayName,
  ) async {
    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (userCredential.user != null) {
        await userCredential.user!.updateDisplayName(displayName);
        
        // Generate and store verification code
        final code = _generateVerificationCode();
        await _storeVerificationCode(email, code);
        debugPrint('📧 VERIFICATION CODE for $email: $code');
        
        // Send verification code via email
        // Note: Firebase Auth doesn't support custom email content directly
        // We'll use the action code settings to send a custom email
        // Create user document in Firestore with unverified status
        final userModel = UserModel(
          uid: userCredential.user!.uid,
          email: email,
          displayName: displayName,
          createdAt: DateTime.now(),
        );
        
        await _firestore
            .collection(AppConstants.usersCollection)
            .doc(userCredential.user!.uid)
            .set(userModel.toMap());
        
        // Account is ready — user is now signed in
      }

      return userCredential;
    } catch (e) {
      rethrow;
    }
  }

  // Verify email with code
  Future<bool> verifyEmailWithCode(String email, String code) async {
    try {
      final doc = await _firestore.collection('verification_codes').doc(email).get();
      
      if (!doc.exists) {
        throw Exception('No verification code found for this email');
      }
      
      final data = doc.data()!;
      final storedCode = data['code'] as String;
      final expiresAt = (data['expiresAt'] as Timestamp).toDate();
      final isVerified = data['isVerified'] as bool;
      
      // Check if already verified
      if (isVerified) {
        return true;
      }
      
      // Check if expired
      if (DateTime.now().isAfter(expiresAt)) {
        throw Exception('Verification code has expired. Please request a new one.');
      }
      
      // Check if code matches
      if (storedCode != code) {
        throw Exception('Invalid verification code');
      }
      
      // Mark as verified
      await _firestore.collection('verification_codes').doc(email).update({
        'isVerified': true,
      });
      
      return true;
    } catch (e) {
      rethrow;
    }
  }
  
  // Check if email is verified via code
  Future<bool> isEmailVerifiedWithCode(String email) async {
    try {
      final doc = await _firestore.collection('verification_codes').doc(email).get();
      
      if (!doc.exists) {
        return false;
      }
      
      final data = doc.data()!;
      return data['isVerified'] as bool? ?? false;
    } catch (e) {
      return false;
    }
  }
  
  // Sign in with email and password
  Future<UserCredential?> signInWithEmail(
    String email,
    String password,
  ) async {
    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return userCredential;
    } catch (e) {
      rethrow;
    }
  }
  
  // Resend verification code
  Future<String> resendVerificationCode(String email) async {
    try {
      // Generate new code
      final code = _generateVerificationCode();
      await _storeVerificationCode(email, code);
      debugPrint('📧 RESENT VERIFICATION CODE for $email: $code');
      return code;
    } catch (e) {
      rethrow;
    }
  }

  // Sign in with Google
  Future<UserCredential?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);

      // Create user document if new user
      if (userCredential.additionalUserInfo?.isNewUser ?? false) {
        final userModel = UserModel(
          uid: userCredential.user!.uid,
          email: userCredential.user!.email ?? '',
          displayName: userCredential.user!.displayName ?? '',
          photoUrl: userCredential.user!.photoURL,
          createdAt: DateTime.now(),
        );

        await _firestore
            .collection(AppConstants.usersCollection)
            .doc(userCredential.user!.uid)
            .set(userModel.toMap());
      }

      return userCredential;
    } catch (e) {
      rethrow;
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {
      // Google Sign-In signOut can fail on web — safe to ignore
    }
    await _auth.signOut();
  }

  // Reset password
  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } catch (e) {
      rethrow;
    }
  }

  // Get user data
  Future<UserModel?> getUserData(String uid) async {
    try {
      final doc = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(uid)
          .get();

      if (doc.exists) {
        return UserModel.fromMap(doc.data()!, uid);
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }
}