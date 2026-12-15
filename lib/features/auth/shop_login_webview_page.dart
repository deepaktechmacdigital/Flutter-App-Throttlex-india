import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'auth_manager.dart';

const Color _shopPurple = Color(0xFF5A31F4);

class ShopLoginWebViewPage extends StatefulWidget {
  final String? initialEmail;

  const ShopLoginWebViewPage({
    super.key,
    this.initialEmail,
  });

  @override
  State<ShopLoginWebViewPage> createState() => _ShopLoginWebViewPageState();
}

class _ShopLoginWebViewPageState extends State<ShopLoginWebViewPage> {
  late final WebViewController _controller;
  bool _isLoading = true;
  bool _handledRedirect = false;

  static const String _storeDomain = 'https://throttlexindia.com/';
  static const String _returnUri = 'https://throttlexindia.com/account/redirect';

  Uri _buildShopLoginUri() {
    final queryParams = <String, String>{
      'analytics_context': 'loginWithShop',
      'authentication_level': 'email',
      'avoid_sdk_session': 'false',
      'compact_layout': 'true',
      'flow': 'default',
      'flow_version': 'unspecified',
      'locale': 'en',
      'next': 'OAuthContinue',
      'preact': 'true',
      'redirect_type': 'iframe',
      'require_verification': 'false',
      'return_uri': _returnUri,
      'sign_up_enabled': 'true',
      'storefront_domain': _storeDomain,
      'supports_context_code_v1': 'true',
      'ux_mode': 'windoid',
    };

    final cleanEmail = widget.initialEmail?.trim() ?? '';
    if (cleanEmail.isNotEmpty) {
      queryParams['login_hint'] = cleanEmail;
    }

    return Uri.https('shop.app', '/accounts/login', queryParams);
  }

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
            _checkRedirectUrl(url);
          },
          onPageFinished: (url) {
            if (mounted) setState(() => _isLoading = false);
            _checkRedirectUrl(url);
          },
          onNavigationRequest: (request) {
            if (_checkRedirectUrl(request.url)) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(_buildShopLoginUri());
  }

  bool _checkRedirectUrl(String url) {
    if (_handledRedirect) return false;
    if (url.startsWith(_returnUri) ||
        url.startsWith('$_storeDomain/account')) {
      _handledRedirect = true;
      _completeShopLogin();
      return true;
    }
    return false;
  }

  Future<void> _completeShopLogin() async {
    final auth = AuthManager.instance as dynamic;
    final email = widget.initialEmail?.trim() ?? '';

    try {
      await auth.completeShopLogin(email: email);
    } catch (_) {
      try {
        await auth.signInWithEmail(email);
      } catch (_) {}
    }

    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Sign in with Shop'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            const LinearProgressIndicator(
              color: _shopPurple,
              minHeight: 2.5,
            ),
        ],
      ),
    );
  }
}