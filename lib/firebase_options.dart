// File generated from official Firebase SDK configs for project `myuang-keuangan-2026`.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for ios - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.macOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for macos - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBy_7DywrsaydYS6biu13sGns8jr193IPw',
    appId: '1:880906806131:web:2086b0bc95c93c47cc1b06',
    messagingSenderId: '880906806131',
    projectId: 'myuang-keuangan-2026',
    authDomain: 'myuang-keuangan-2026.firebaseapp.com',
    storageBucket: 'myuang-keuangan-2026.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAFdCAl2RB9OyNk7HTYqNddKIsHyKE36N4',
    appId: '1:880906806131:android:bc0e368dd896720bcc1b06',
    messagingSenderId: '880906806131',
    projectId: 'myuang-keuangan-2026',
    storageBucket: 'myuang-keuangan-2026.firebasestorage.app',
  );
}
