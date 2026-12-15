import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../cart/cart_manager.dart';

const Color _brandOrange = Color(0xFFFF4D00);

class CheckoutPage extends StatefulWidget {
  final String checkoutUrl;

  const CheckoutPage({
    super.key,
    required this.checkoutUrl,
  });

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  late final WebViewController _controller;
  bool _isLoading = true;
  bool _orderCompleted = false;

  @override
  void initState() {
    super.initState();

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            if (mounted) setState(() => _isLoading = true);
            _checkOrderComplete(url);
          },
          onPageFinished: (url) {
            if (mounted) setState(() => _isLoading = false);
            _checkOrderComplete(url);
          },
          onNavigationRequest: (request) async {
            final url = request.url;

            // 1. Agar UPI / GPay / PhonePe / Paytm link aaye toh payment app open karein
            if (!url.startsWith('http://') && !url.startsWith('https://')) {
              final uri = Uri.tryParse(url);
              if (uri != null && await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
              return NavigationDecision.prevent;
            }

            final uri = Uri.tryParse(url);
            if (uri != null) {
              final path = uri.path.toLowerCase();
              final host = uri.host.toLowerCase();

              // 2. Agar store domain par checkout se bahar (homepage/cart/collections) jaane ki koshish ho
              final isStoreDomain = host.contains('throttlex');
              final isCheckoutPath = path.contains('/checkouts') ||
                  path.contains('/checkout') ||
                  path.contains('/cart/c/') ||
                  path.contains('/thank_you') ||
                  path.contains('/thank-you') ||
                  path.contains('/orders') ||
                  path.contains('/wpm@') ||
                  path.contains('/services/');

              if (isStoreDomain && !isCheckoutPath) {
                if (mounted) {
                  Navigator.popUntil(context, (route) => route.isFirst);
                }
                return NavigationDecision.prevent;
              }
            }

            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.checkoutUrl));
  }

  void _checkOrderComplete(String url) {
    if (_orderCompleted) return;
    if (url.contains('/thank_you') || url.contains('/thank-you')) {
      _orderCompleted = true;
      CartManager.instance.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Checkout',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            const Center(
              child: CircularProgressIndicator(color: _brandOrange),
            ),
        ],
      ),
    );
  }
}