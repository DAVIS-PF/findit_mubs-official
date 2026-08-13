// Firebase configuration for FindIT MUBS
// IMPORTANT: Replace the values below with your actual Firebase project credentials
// Get these from: Firebase Console > Project Settings > Your apps > Web app

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  // Firebase Web configuration
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCX_s_VaBfXEHnIW4HAuwb1rIWJDcXcmps',
    appId: '1:175055298533:web:22ab50ed76db4fd3ee590c',
    messagingSenderId: '175055298533',
    projectId: 'findit-mubs-web',
    authDomain: 'findit-mubs-web.firebaseapp.com',
    storageBucket: 'findit-mubs-web.firebasestorage.app',
    measurementId: 'G-RVH4RRJYGX',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCX_s_VaBfXEHnIW4HAuwb1rIWJDcXcmps',
    appId: '1:175055298533:android:22ab50ed76db4fd3ee590c',
    messagingSenderId: '175055298533',
    projectId: 'findit-mubs-web',
    storageBucket: 'findit-mubs-web.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyC_REPLACE_WITH_YOUR_IOS_API_KEY',
    appId: '1:123456789:ios:REPLACE_WITH_YOUR_APP_ID',
    messagingSenderId: '123456789',
    projectId: 'your-project-id',
    storageBucket: 'your-project-id.appspot.com',
    iosClientId: 'REPLACE_WITH_YOUR_IOS_CLIENT_ID',
    iosBundleId: 'com.example.findit_mubs',
  );
}