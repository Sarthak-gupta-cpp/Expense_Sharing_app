import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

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
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        return linux;
      default:
        return android;
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAc09CT8-GuuwlwLDinhJ4-wL8zZ_3ny7M',
    appId: '1:267847271346:android:f0f9cb7d92406abcefdaab',
    messagingSenderId: '267847271346',
    projectId: 'splittr-3a3e0',
    storageBucket: 'splittr-3a3e0.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyBl8mtPTS8izWcFkKOUtj7Vg1W13tU_q9A',
    appId: '1:267847271346:ios:b5cd65189ec0f1a0efdaab',
    messagingSenderId: '267847271346',
    projectId: 'splittr-3a3e0',
    storageBucket: 'splittr-3a3e0.firebasestorage.app',
    iosBundleId: 'com.example.newapp',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'demo-macos-api-key',
    appId: '1:000000000000:macos:0000000000000000',
    messagingSenderId: '000000000000',
    projectId: 'splitwise-demo-local',
    storageBucket: 'splitwise-demo-local.appspot.com',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'demo-windows-api-key',
    appId: '1:000000000000:windows:0000000000000000',
    messagingSenderId: '000000000000',
    projectId: 'splitwise-demo-local',
    storageBucket: 'splitwise-demo-local.appspot.com',
  );

  static const FirebaseOptions linux = FirebaseOptions(
    apiKey: 'demo-linux-api-key',
    appId: '1:000000000000:linux:0000000000000000',
    messagingSenderId: '000000000000',
    projectId: 'splitwise-demo-local',
    storageBucket: 'splitwise-demo-local.appspot.com',
  );

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCIvbTkoBik5YXGcZO9YEs89LqaDd4gCHU',
    appId: '1:267847271346:web:70c5de90bcec70d5efdaab',
    messagingSenderId: '267847271346',
    projectId: 'splittr-3a3e0',
    authDomain: 'splittr-3a3e0.firebaseapp.com',
    storageBucket: 'splittr-3a3e0.firebasestorage.app',
    measurementId: 'G-59X8YR5H8W',
  );

}