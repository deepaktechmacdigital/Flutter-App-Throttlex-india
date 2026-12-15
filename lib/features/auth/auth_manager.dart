import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

class AuthManager extends ChangeNotifier {
  AuthManager._();
  static final AuthManager instance = AuthManager._();

  // Apni store details yahan update karein:
  static const String _storeDomain = 'throttlexindia.com';
  static const String _clientId = 'fec0e612-98d5-4ee5-b799-d807286b4528';
  static const String _callbackScheme = 'shop.78794784955.throttlexindia';
  static const String _redirectUri = '$_callbackScheme://callback';

  // ==================== [PLAY REVIEW BYPASS - REMOVE AFTER APPROVAL] ====================
  // Ye same Email & Password Google Play Console -> App Access me Reviewer ko dein:
  static const String reviewerEmail = 'reviewer@throttlexindia.com';
  static const String reviewerPassword = 'ThrottleX@Review2026';
  static const String _reviewerName = 'App Reviewer';
  static const _kReviewerBypassKey = 'shopify_ca_reviewer_bypass';
  // =====================================================================================

  static const _kAccessTokenKey = 'shopify_ca_access_token';
  static const _kRefreshTokenKey = 'shopify_ca_refresh_token';
  static const _kExpiresAtKey = 'shopify_ca_expires_at';
  static const _kCustomerIdKey = 'shopify_ca_customer_id';
  static const _kFullNameKey = 'shopify_ca_full_name';
  static const _kEmailKey = 'shopify_ca_email';

  bool _isLoggedIn = false;
  bool _isReviewerBypass = false; // [PLAY REVIEW BYPASS - REMOVE AFTER APPROVAL]
  String _fullName = '';
  String _email = '';
  String? _customerId;
  String? _sessionToken;
  String? _refreshToken;
  DateTime? _expiresAt;

  String? _authEndpoint;
  String? _tokenEndpoint;
  String? _graphqlEndpoint;

  bool get isLoggedIn => _isLoggedIn;
  bool get isReviewerBypass => _isReviewerBypass; // [PLAY REVIEW BYPASS - REMOVE AFTER APPROVAL]
  String get fullName => _fullName.isNotEmpty ? _fullName : 'Customer';
  String get email => _email;
  String? get customerId => _customerId;
  String? get sessionToken => _sessionToken;
  String? get accessToken => _sessionToken;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();

    // [PLAY REVIEW BYPASS - REMOVE AFTER APPROVAL]
    final isBypass = prefs.getBool(_kReviewerBypassKey) ?? false;
    final savedToken = prefs.getString(_kAccessTokenKey);
    if (!isBypass && (savedToken == null || savedToken.isEmpty)) return;

    _isReviewerBypass = isBypass;
    _sessionToken = isBypass ? null : savedToken;
    _refreshToken = isBypass ? null : prefs.getString(_kRefreshTokenKey);
    _customerId = prefs.getString(_kCustomerIdKey);
    _fullName = prefs.getString(_kFullNameKey) ?? '';
    _email = prefs.getString(_kEmailKey) ?? '';
    final expMs = prefs.getInt(_kExpiresAtKey);
    if (expMs != null && !isBypass) {
      _expiresAt = DateTime.fromMillisecondsSinceEpoch(expMs);
    }
    _isLoggedIn = true;
    notifyListeners();

    if (!_isReviewerBypass) {
      await refreshTokenIfNeeded();
    }
  }

  // ==================== [PLAY REVIEW BYPASS - REMOVE AFTER APPROVAL] ====================
  Future<void> loginReviewerBypass({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail != reviewerEmail.toLowerCase() ||
        password != reviewerPassword) {
      throw Exception('Invalid email or password.');
    }

    _isLoggedIn = true;
    _isReviewerBypass = true;
    _sessionToken = null;
    _refreshToken = null;
    _expiresAt = null;
    _customerId = 'reviewer_bypass';
    _email = reviewerEmail;
    _fullName = _reviewerName;

    await _persistSession();
    notifyListeners();
  }
  // =====================================================================================

  Future<void> _discoverEndpoints() async {
    if (_authEndpoint != null &&
        _tokenEndpoint != null &&
        _graphqlEndpoint != null) {
      return;
    }

    final oidcRes = await http.get(
      Uri.https(_storeDomain, '/.well-known/openid-configuration'),
    );
    if (oidcRes.statusCode != 200) {
      throw Exception('Shopify OpenID configuration load nahi ho payi.');
    }
    final oidc = jsonDecode(oidcRes.body) as Map<String, dynamic>;
    _authEndpoint = oidc['authorization_endpoint']?.toString();
    _tokenEndpoint = oidc['token_endpoint']?.toString();

    final apiRes = await http.get(
      Uri.https(_storeDomain, '/.well-known/customer-account-api'),
    );
    if (apiRes.statusCode != 200) {
      throw Exception('Shopify Customer Account API endpoint nahi mila.');
    }
    final api = jsonDecode(apiRes.body) as Map<String, dynamic>;
    _graphqlEndpoint = api['graphql_api']?.toString();

    if (_authEndpoint == null ||
        _tokenEndpoint == null ||
        _graphqlEndpoint == null) {
      throw Exception('Shopify OAuth endpoints incomplete hain.');
    }
  }

  String _randomUrlSafe(int length) {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final rnd = Random.secure();
    return List.generate(length, (_) => chars[rnd.nextInt(chars.length)]).join();
  }

  String _sha256Challenge(String verifier) {
    final digest = sha256.convert(utf8.encode(verifier));
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }

  /// In-app WebView se Shopify Email + 6-digit OTP login (Returns false if user closed)
  Future<bool> loginWithShopify(
      BuildContext context, {
        String? firstName,
        String? lastName,
      }) async {
    await _discoverEndpoints();

    final codeVerifier = _randomUrlSafe(64);
    final codeChallenge = _sha256Challenge(codeVerifier);
    final state = _randomUrlSafe(24);
    final nonce = _randomUrlSafe(24);

    final baseAuthUri = Uri.parse(_authEndpoint!);
    final authUri = baseAuthUri.replace(
      queryParameters: {
        ...baseAuthUri.queryParameters,
        'client_id': _clientId,
        'response_type': 'code',
        'redirect_uri': _redirectUri,
        'scope': 'openid email customer-account-api:full',
        'state': state,
        'nonce': nonce,
        'code_challenge': codeChallenge,
        'code_challenge_method': 'S256',
      },
    );

    if (!context.mounted) return false;
    final callbackUrl = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => _ShopifyAuthWebViewPage(
          authUrl: authUri.toString(),
          redirectUri: _redirectUri,
        ),
      ),
    );

    if (callbackUrl == null || callbackUrl.isEmpty) {
      return false;
    }

    final callbackUri = Uri.parse(callbackUrl);
    final returnedError = callbackUri.queryParameters['error'];
    if (returnedError != null) {
      throw Exception(
        callbackUri.queryParameters['error_description'] ?? returnedError,
      );
    }

    if (callbackUri.queryParameters['state'] != state) {
      throw Exception('Security state mismatch. Please try again.');
    }

    final code = callbackUri.queryParameters['code'];
    if (code == null || code.isEmpty) {
      throw Exception('Authorization code nahi mila.');
    }

    final tokenRes = await http.post(
      Uri.parse(_tokenEndpoint!),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'grant_type': 'authorization_code',
        'client_id': _clientId,
        'redirect_uri': _redirectUri,
        'code': code,
        'code_verifier': codeVerifier,
      },
    );

    final tokenData = _decodeBody(tokenRes.body);
    if (tokenRes.statusCode < 200 || tokenRes.statusCode >= 300) {
      throw Exception(
        tokenData['error_description'] ??
            tokenData['error'] ??
            'Token exchange failed.',
      );
    }

    final accessToken = tokenData['access_token']?.toString();
    if (accessToken == null || accessToken.isEmpty) {
      throw Exception('Access token nahi mila.');
    }

    _isReviewerBypass = false;
    _sessionToken = accessToken;
    _refreshToken = tokenData['refresh_token']?.toString();
    final expiresIn = int.tryParse(tokenData['expires_in']?.toString() ?? '');
    _expiresAt = expiresIn != null
        ? DateTime.now().add(Duration(seconds: expiresIn))
        : null;

    if ((firstName != null && firstName.trim().isNotEmpty) ||
        (lastName != null && lastName.trim().isNotEmpty)) {
      await _updateCustomerName(
        accessToken: accessToken,
        firstName: firstName?.trim(),
        lastName: lastName?.trim(),
      );
    }

    await _fetchAndSaveCustomerProfile(accessToken);
    return true;
  }

  Future<void> _updateCustomerName({
    required String accessToken,
    String? firstName,
    String? lastName,
  }) async {
    try {
      await _discoverEndpoints();
      const mutation = r'''
        mutation CustomerUpdate($input: CustomerUpdateInput!) {
          customerUpdate(input: $input) {
            customer {
              firstName
              lastName
            }
            userErrors {
              message
            }
          }
        }
      ''';

      final input = <String, dynamic>{};
      if (firstName != null && firstName.isNotEmpty) {
        input['firstName'] = firstName;
      }
      if (lastName != null && lastName.isNotEmpty) {
        input['lastName'] = lastName;
      }
      if (input.isEmpty) return;

      await http.post(
        Uri.parse(_graphqlEndpoint!),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': accessToken,
        },
        body: jsonEncode({
          'query': mutation,
          'variables': {'input': input},
        }),
      );
    } catch (_) {}
  }

  Future<void> _fetchAndSaveCustomerProfile(String accessToken) async {
    await _discoverEndpoints();
    const query = r'''
      query GetProfile {
        customer {
          id
          firstName
          lastName
          emailAddress {
            emailAddress
          }
        }
      }
    ''';

    final res = await http.post(
      Uri.parse(_graphqlEndpoint!),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': accessToken,
      },
      body: jsonEncode({'query': query}),
    );

    final body = _decodeBody(res.body);
    final customer = body['data']?['customer'] as Map<String, dynamic>?;

    final first = (customer?['firstName'] ?? '').toString().trim();
    final last = (customer?['lastName'] ?? '').toString().trim();
    final combined = '$first $last'.trim();

    _isLoggedIn = true;
    _isReviewerBypass = false;
    _customerId = customer?['id']?.toString();
    _email = (customer?['emailAddress']?['emailAddress'] ?? '').toString();
    _fullName = combined.isNotEmpty ? combined : _email;

    await _persistSession();
    notifyListeners();
  }

  Future<void> refreshTokenIfNeeded() async {
    if (_isReviewerBypass) return; // [PLAY REVIEW BYPASS - REMOVE AFTER APPROVAL]
    if (_refreshToken == null || _refreshToken!.isEmpty) return;
    if (_expiresAt != null &&
        DateTime.now().isBefore(_expiresAt!.subtract(const Duration(minutes: 2)))) {
      return;
    }

    try {
      await _discoverEndpoints();
      final res = await http.post(
        Uri.parse(_tokenEndpoint!),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'grant_type': 'refresh_token',
          'client_id': _clientId,
          'refresh_token': _refreshToken!,
        },
      );

      if (res.statusCode >= 200 && res.statusCode < 300) {
        final data = _decodeBody(res.body);
        final newToken = data['access_token']?.toString();
        if (newToken != null && newToken.isEmpty == false) {
          _sessionToken = newToken;
          _refreshToken = data['refresh_token']?.toString() ?? _refreshToken;
          final expiresIn = int.tryParse(data['expires_in']?.toString() ?? '');
          _expiresAt = expiresIn != null
              ? DateTime.now().add(Duration(seconds: expiresIn))
              : null;
          await _persistSession();
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  Future<void> _persistSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kReviewerBypassKey, _isReviewerBypass);
    if (_sessionToken != null) {
      await prefs.setString(_kAccessTokenKey, _sessionToken!);
    } else {
      await prefs.remove(_kAccessTokenKey);
    }
    if (_refreshToken != null) {
      await prefs.setString(_kRefreshTokenKey, _refreshToken!);
    } else {
      await prefs.remove(_kRefreshTokenKey);
    }
    if (_expiresAt != null) {
      await prefs.setInt(_kExpiresAtKey, _expiresAt!.millisecondsSinceEpoch);
    } else {
      await prefs.remove(_kExpiresAtKey);
    }
    if (_customerId != null) {
      await prefs.setString(_kCustomerIdKey, _customerId!);
    }
    await prefs.setString(_kFullNameKey, _fullName);
    await prefs.setString(_kEmailKey, _email);
  }

  Future<void> logout() async {
    _isLoggedIn = false;
    _isReviewerBypass = false;
    _fullName = '';
    _email = '';
    _customerId = null;
    _sessionToken = null;
    _refreshToken = null;
    _expiresAt = null;
    notifyListeners();

    try {
      await WebViewCookieManager().clearCookies();
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kReviewerBypassKey);
    await prefs.remove(_kAccessTokenKey);
    await prefs.remove(_kRefreshTokenKey);
    await prefs.remove(_kExpiresAtKey);
    await prefs.remove(_kCustomerIdKey);
    await prefs.remove(_kFullNameKey);
    await prefs.remove(_kEmailKey);
  }

  Map<String, dynamic> _decodeBody(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }
}

class _ShopifyAuthWebViewPage extends StatefulWidget {
  final String authUrl;
  final String redirectUri;

  const _ShopifyAuthWebViewPage({
    required this.authUrl,
    required this.redirectUri,
  });

  @override
  State<_ShopifyAuthWebViewPage> createState() =>
      _ShopifyAuthWebViewPageState();
}

class _ShopifyAuthWebViewPageState extends State<_ShopifyAuthWebViewPage> {
  late final WebViewController _controller;
  bool _isLoading = true;
  bool _done = false;

  Future<void> _hideFooterPolicy() async {
    const js = '''
      (function() {
        var styleId = 'hide-shopify-footer-style';
        if (!document.getElementById(styleId)) {
          var style = document.createElement('style');
          style.id = styleId;
          style.innerHTML = 'footer, [data-testid="footer"], a[href*="privacy-policy"], a[href*="/policies/"] { display: none !important; visibility: hidden !important; }';
          if (document.head) document.head.appendChild(style);
        }
        document.querySelectorAll('footer, a, button').forEach(function(el) {
          var txt = (el.innerText || '').trim().toLowerCase();
          if (txt === 'privacy policy') {
            el.style.display = 'none';
          }
        });
      })();
    ''';
    try {
      await _controller.runJavaScript(js);
    } catch (_) {}
  }

  bool _isStoreLogoOrHomeUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();

    final isOurStoreDomain =
        host == AuthManager._storeDomain || host.endsWith('.myshopify.com');
    final isAuthPath =
        path.startsWith('/oauth') || path.startsWith('/.well-known');

    return isOurStoreDomain && !isAuthPath;
  }

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoading = true);
          },
          onProgress: (progress) {
            if (progress >= 70) {
              _hideFooterPolicy();
            }
          },
          onPageFinished: (_) {
            _hideFooterPolicy();
            if (mounted) setState(() => _isLoading = false);
          },
          onNavigationRequest: (request) {
            if (!_done && request.url.startsWith(widget.redirectUri)) {
              _done = true;
              if (mounted) {
                Navigator.pop(context, request.url);
              }
              return NavigationDecision.prevent;
            }

            // NAMAH logo ya store home par click ho toh website ke bajaye app ke home par wapas le aaye
            if (!_done && _isStoreLogoOrHomeUrl(request.url)) {
              _done = true;
              if (mounted) {
                Navigator.of(context).popUntil((route) => route.isFirst);
              }
              return NavigationDecision.prevent;
            }

            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.authUrl));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Sign In'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            const LinearProgressIndicator(
              color: Color(0xFFFF4D00),
              minHeight: 2,
            ),
        ],
      ),
    );
  }
}