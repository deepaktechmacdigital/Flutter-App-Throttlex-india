import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'app.dart';
import 'features/auth/auth_manager.dart';
import 'features/cart/cart_manager.dart';
import 'features/wishlist/wishlist_manager.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AuthManager.instance.init();
  await CartManager.instance.loadCart();
  await WishlistManager.instance.loadWishlist();

  bool firebaseReady = false;
  try {
    await Firebase.initializeApp();
    firebaseReady = true;
  } catch (e) {
    debugPrint('Firebase init error: $e');
  }

  final clarityConfig = ClarityConfig(
    projectId: "ztfqgh68g0", // Yahan apni Clarity Project ID daalein
    logLevel: LogLevel.None,
  );

  runApp(
    ClarityWidget(
      app: const ThrottleXApp(),
      clarityConfig: clarityConfig,
    ),
  );

  if (firebaseReady) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.instance.init();
      FirebaseAnalytics.instance.logAppOpen();
    });
  }
}