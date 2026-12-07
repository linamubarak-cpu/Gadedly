// Firebase configuration for project "gadedly-2db3c".
// Values come from google-services.json (Android) and GoogleService-Info.plist (iOS).
// These are public client identifiers, not secrets — access is controlled by firestore.rules.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      if (web.appId.startsWith('PASTE')) {
        throw UnsupportedError('To run in Chrome, register a Web app in Firebase (Project settings → Add app → Web) and paste its appId into lib/firebase_options.dart.');
      }
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError('Gadedly mobile is configured for Android and iOS only.');
    }
  }

  // Web (Chrome) — from Firebase console → Project settings → Your apps → Web app → firebaseConfig.
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCYTzEg1vIe0MircQrvLkqkhEL1XWjkKAU',
    appId: '1:450987969243:web:698023b536edc355121afe',
    messagingSenderId: '450987969243',
    projectId: 'gadedly-2db3c',
    authDomain: 'gadedly-2db3c.firebaseapp.com',
    storageBucket: 'gadedly-2db3c.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyARUjkrW0PtD1kOUJywjaK7gumCX8SOWEg',
    appId: '1:450987969243:android:42a62f05279e5845121afe',
    messagingSenderId: '450987969243',
    projectId: 'gadedly-2db3c',
    storageBucket: 'gadedly-2db3c.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyCrGqUPrLl3aTbNhkpV3mPWlTSYShWLgG8',
    appId: '1:450987969243:ios:88d99062cad0066b121afe',
    messagingSenderId: '450987969243',
    projectId: 'gadedly-2db3c',
    storageBucket: 'gadedly-2db3c.firebasestorage.app',
    iosBundleId: 'com.company.gadedly',
  );
}
