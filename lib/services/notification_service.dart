import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'shopify_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint('Background notification: ${message.notification?.title}');
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static final GlobalKey<ScaffoldMessengerState> messengerKey =
  GlobalKey<ScaffoldMessengerState>();
  static final GlobalKey<NavigatorState> navigatorKey =
  GlobalKey<NavigatorState>();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  Future<void> init() async {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    debugPrint('Notification permission: ${settings.authorizationStatus}');

    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    try {
      final token = await _messaging.getToken();
      debugPrint('=== FCM TOKEN ===\n$token\n=================');
    } catch (e) {
      debugPrint('FCM token error: $e');
    }

    try {
      await _messaging.subscribeToTopic('all_users');
    } catch (e) {
      debugPrint('Topic subscribe error: $e');
    }

    // 1. Jab app KHULA ho aur notification aaye
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final title = message.notification?.title ?? 'New Offer';
      final body = message.notification?.body ?? '';
      final hasCollection =
      (message.data['collection_handle']?.toString().trim().isNotEmpty ??
          false);

      messengerKey.currentState?.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF1F2937),
          duration: const Duration(seconds: 5),
          action: hasCollection
              ? SnackBarAction(
            label: 'View',
            textColor: const Color(0xFFFF4D00),
            onPressed: () => _handleNotificationNavigation(message.data),
          )
              : null,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              if (body.isNotEmpty)
                Text(
                  body,
                  style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                ),
            ],
          ),
        ),
      );
    });

    // 2. App background me tha aur user ne notification par click kiya
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleNotificationNavigation(message.data);
    });

    // 3. App bilkul band tha aur user ne notification par click karke khola
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      _handleNotificationNavigation(initialMessage.data);
    }
  }

  void _handleNotificationNavigation(Map<String, dynamic> data) {
    final handle = data['collection_handle']?.toString().trim() ?? '';
    if (handle.isEmpty) return;

    final title = data['collection_title']?.toString().trim() ?? '';

    WidgetsBinding.instance.addPostFrameCallback((_) {
      navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (_) => _NotificationCollectionPage(
            handle: handle,
            title: title.isNotEmpty ? title : 'Special Offers',
          ),
        ),
      );
    });
  }
}

class _NotificationCollectionPage extends StatefulWidget {
  final String handle;
  final String title;

  const _NotificationCollectionPage({
    required this.handle,
    required this.title,
  });

  @override
  State<_NotificationCollectionPage> createState() =>
      _NotificationCollectionPageState();
}

class _NotificationCollectionPageState
    extends State<_NotificationCollectionPage> {
  late Future<JsonList> _productsFuture;

  @override
  void initState() {
    super.initState();
    _productsFuture = ShopifyService.getCollectionProducts(
      handle: widget.handle,
      first: 30,
    );
  }

  Future<void> _refresh() async {
    final future = ShopifyService.getCollectionProducts(
      handle: widget.handle,
      first: 30,
    );
    setState(() {
      _productsFuture = future;
    });
    try {
      await future;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F7),
      appBar: AppBar(
        title: Text(
          widget.title,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      ),
      body: FutureBuilder<JsonList>(
        future: _productsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFFFF4D00)),
            );
          }

          if (snapshot.hasError) {
            return RefreshIndicator(
              color: const Color(0xFFFF4D00),
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 150),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        snapshot.error.toString().replaceFirst('Exception: ', ''),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          final products = snapshot.data ?? [];
          if (products.isEmpty) {
            return RefreshIndicator(
              color: const Color(0xFFFF4D00),
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 180),
                  Center(
                    child: Text('Is collection me koi product nahi mila.'),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            color: const Color(0xFFFF4D00),
            onRefresh: _refresh,
            child: GridView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(14),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.72,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: products.length,
              itemBuilder: (context, index) {
                final p = products[index];
                final title = p['title']?.toString() ?? '';
                final imgUrl = p['featuredImage']?['url']?.toString();
                final price = p['priceRange']?['minVariantPrice']?['amount']
                    ?.toString() ??
                    '0';
                final currency = p['priceRange']?['minVariantPrice']
                ?['currencyCode']
                    ?.toString() ??
                    'INR';

                return Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          color: const Color(0xFFF3F4F6),
                          child: (imgUrl != null && imgUrl.isNotEmpty)
                              ? Image.network(imgUrl, fit: BoxFit.cover)
                              : const Icon(Icons.image_not_supported_outlined),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${currency == 'INR' ? '₹' : '$currency '}${(double.tryParse(price.toString()) ?? 0).toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFFF4D00),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}