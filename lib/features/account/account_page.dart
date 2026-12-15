import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../../services/shopify_service.dart';
import '../auth/auth_manager.dart';
import '../auth/login_page.dart';
import '../cart/cart_page.dart';
import 'orders_page.dart';
import 'profile_page.dart';

const Color _brandOrange = Color(0xFFFF4D00);
const String _storeSupportEmail = 'developer.mayurpatel@gmail.com';

const String _web3FormsAccessKey = '350f83ac-13c6-48a9-bc8b-043a18badd6a';

class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  Future<void> _refreshAccount() async {
    await AuthManager.instance.refreshTokenIfNeeded();
  }

  String _encodeQueryParameters(Map<String, String> params) {
    return params.entries
        .map((e) =>
    '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
        .join('&');
  }

  Future<void> _showDeleteAccountDialog(
      BuildContext context,
      AuthManager auth,
      ) async {
    final email = auth.email.trim();
    final rawName = auth.fullName.trim();
    final hasName = rawName.isNotEmpty &&
        rawName.toLowerCase() != 'customer' &&
        rawName.toLowerCase() != email.toLowerCase() &&
        !rawName.contains('@');

    final reasonCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          title: const Row(
            children: [
              Icon(Icons.delete_forever_outlined, color: Colors.red),
              SizedBox(width: 8),
              Text(
                'Delete Account',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Kya aap apna account delete karne ki request store ko bhejna chahte hain?',
                  style: TextStyle(fontSize: 13.5, color: Colors.black87),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Registered Email',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: Text(
                    email.isNotEmpty ? email : 'Not available',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Message / Reason (Optional)',
                    hintText: 'Account delete karne ki wajah likhein...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.black54),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: const Text(
                'Send Request',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );

    final reasonText = reasonCtrl.text.trim();
    Future.delayed(const Duration(milliseconds: 300), reasonCtrl.dispose);

    if (confirmed != true) return;

    final bodyBuffer = StringBuffer()
      ..writeln('Account Deletion Request')
      ..writeln('Registered Email: $email');
    if (hasName) {
      bodyBuffer.writeln('Customer Name: $rawName');
    }
    if (reasonText.isNotEmpty) {
      bodyBuffer.writeln('Reason: $reasonText');
    }

    // Agar Web3Forms key set hai toh seedha app ke andar se email bhejein
    if (_web3FormsAccessKey != 'YOUR_WEB3FORMS_ACCESS_KEY' &&
        _web3FormsAccessKey.isNotEmpty) {
      try {
        final res = await http.post(
          Uri.parse('https://api.web3forms.com/submit'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'access_key': _web3FormsAccessKey,
            'subject': 'Delete Account Request - $email',
            'from_name': hasName ? rawName : email,
            'email': email,
            'message': bodyBuffer.toString(),
          }),
        );
        final decoded = jsonDecode(res.body);
        if (!context.mounted) return;
        if (res.statusCode == 200 && decoded['success'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Delete account request store ko bhej di gayi hai.'),
              backgroundColor: Colors.green,
            ),
          );
          return;
        }
      } catch (_) {}
    }

    // Fallback: mailto
    final mailtoUri = Uri(
      scheme: 'mailto',
      path: _storeSupportEmail,
      query: _encodeQueryParameters({
        'subject': 'Delete Account Request - $email',
        'body': bodyBuffer.toString(),
      }),
    );

    final launched = await launchUrl(
      mailtoUri,
      mode: LaunchMode.externalApplication,
    );

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          launched
              ? 'Delete account request email ready ho gayi hai. Email app se Send kar dein.'
              : 'Email send nahi ho paya. Kripya $_storeSupportEmail par contact karein.',
        ),
        backgroundColor: launched ? Colors.green : Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthManager.instance;

    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        final rawName = auth.fullName.trim();
        final email = auth.email.trim();
        final hasName = rawName.isNotEmpty &&
            rawName.toLowerCase() != 'customer' &&
            rawName.toLowerCase() != email.toLowerCase() &&
            !rawName.contains('@');

        return RefreshIndicator(
          color: _brandOrange,
          onRefresh: _refreshAccount,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEEEEEE)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 28,
                          backgroundColor: Color(0xFFFFE5DA),
                          child: Icon(Icons.person, color: _brandOrange, size: 30),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (auth.isLoggedIn && hasName)
                                    ? rawName
                                    : 'Welcome to ThrottleX',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                auth.isLoggedIn
                                    ? email
                                    : 'Sign in to access your account',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (!auth.isLoggedIn) ...[
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: _brandOrange,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const LoginPage(),
                              ),
                            );
                          },
                          child: const Text(
                            'Sign In',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Column(
                  children: [
                    if (auth.isLoggedIn) ...[
                      ListTile(
                        leading: const Icon(
                          Icons.badge_outlined,
                          color: _brandOrange,
                        ),
                        title: const Text('My Profile'),
                        subtitle: const Text(
                          'Name & Email',
                          style: TextStyle(fontSize: 12),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ProfilePage(),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1),
                    ],
                    ListTile(
                      leading: const Icon(
                        Icons.shopping_cart_outlined,
                        color: _brandOrange,
                      ),
                      title: const Text('My Cart'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const CartPage()),
                        );
                      },
                    ),
                    if (auth.isLoggedIn) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(
                          Icons.shopping_bag_outlined,
                          color: _brandOrange,
                        ),
                        title: const Text('My Orders'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const OrdersPage(),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(
                          Icons.delete_forever_outlined,
                          color: Colors.red,
                        ),
                        title: const Text(
                          'Delete Account',
                          style: TextStyle(color: Colors.red),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showDeleteAccountDialog(context, auth),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.logout, color: Colors.red),
                        title: const Text(
                          'Logout',
                          style: TextStyle(color: Colors.red),
                        ),
                        onTap: () {
                          auth.logout();
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Column(
                  children: [
                    _buildPolicyTile(
                      context: context,
                      icon: Icons.privacy_tip_outlined,
                      title: 'Privacy Policy',
                      policyKey: 'privacyPolicy',
                    ),
                    const Divider(height: 1),
                    _buildPolicyTile(
                      context: context,
                      icon: Icons.description_outlined,
                      title: 'Terms and Conditions',
                      policyKey: 'termsOfService',
                    ),
                    const Divider(height: 1),
                    _buildPolicyTile(
                      context: context,
                      icon: Icons.local_shipping_outlined,
                      title: 'Shipment Policy',
                      policyKey: 'shippingPolicy',
                    ),
                    const Divider(height: 1),
                    _buildPolicyTile(
                      context: context,
                      icon: Icons.assignment_return_outlined,
                      title: 'Return & Refund Policy',
                      policyKey: 'refundPolicy',
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.support_agent_outlined,
                        color: _brandOrange,
                      ),
                      title: const Text('Support'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SupportContactPage(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPolicyTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String policyKey,
  }) {
    return ListTile(
      leading: Icon(icon, color: _brandOrange),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PolicyDetailPage(
              title: title,
              policyKey: policyKey,
            ),
          ),
        );
      },
    );
  }
}

// ==================== NATIVE FLUTTER CONTACT FORM (NO WEBVIEW) ====================
class SupportContactPage extends StatefulWidget {
  const SupportContactPage({super.key});

  @override
  State<SupportContactPage> createState() => _SupportContactPageState();
}

class _SupportContactPageState extends State<SupportContactPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _commentCtrl = TextEditingController();

  bool _isSending = false;
  bool _sentSuccess = false;

  @override
  void initState() {
    super.initState();
    final auth = AuthManager.instance;
    final email = auth.email.trim();
    final rawName = auth.fullName.trim();
    final hasName = rawName.isNotEmpty &&
        rawName.toLowerCase() != 'customer' &&
        rawName.toLowerCase() != email.toLowerCase() &&
        !rawName.contains('@');

    _nameCtrl = TextEditingController(text: hasName ? rawName : '');
    _emailCtrl = TextEditingController(text: email);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_web3FormsAccessKey == 'YOUR_WEB3FORMS_ACCESS_KEY' ||
        _web3FormsAccessKey.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Web3Forms Access Key set karein (web3forms.com se free milti hai).',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSending = true;
      _sentSuccess = false;
    });

    try {
      final res = await http.post(
        Uri.parse('https://api.web3forms.com/submit'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'access_key': _web3FormsAccessKey,
          'subject': 'New Customer Support Inquiry',
          'from_name': _nameCtrl.text.trim().isNotEmpty
              ? _nameCtrl.text.trim()
              : _emailCtrl.text.trim(),
          'name': _nameCtrl.text.trim(),
          'email': _emailCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim(),
          'message': _commentCtrl.text.trim(),
        }),
      );

      final data = jsonDecode(res.body);
      if (!mounted) return;

      if (res.statusCode == 200 && data['success'] == true) {
        _nameCtrl.clear();
        _emailCtrl.clear();
        _phoneCtrl.clear();
        _commentCtrl.clear();
        _formKey.currentState?.reset();
        setState(() {
          _isSending = false;
          _sentSuccess = true;
        });
      } else {
        setState(() => _isSending = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
            Text(data['message']?.toString() ?? 'Message send nahi hua.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
          Text('Error: ${e.toString().replaceFirst('Exception: ', '')}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF6B7280), fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      filled: true,
      fillColor: Colors.white,
      enabledBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: Color(0xFFD1D5DB)),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: Colors.black87, width: 1.3),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: Colors.red, width: 1.3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Support',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0.5,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'CONTACT US',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: Color(0xFF111111),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                "We're here to help! Get in touch with our team for any queries or support.",
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: Color(0xFF4B5563),
                ),
              ),
              const SizedBox(height: 20),
              if (_sentSuccess) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    border: Border.all(color: const Color(0xFF16A34A)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.check_circle,
                          color: Color(0xFF16A34A), size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Thanks for contacting us. We will get back to you soon!',
                          style: TextStyle(
                            color: Color(0xFF15803D),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              TextFormField(
                controller: _nameCtrl,
                decoration: _inputDecoration('Name'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: _inputDecoration('Email *'),
                validator: (val) {
                  final v = val?.trim() ?? '';
                  if (v.isEmpty || !v.contains('@')) {
                    return 'Kripya valid email daalein';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: _inputDecoration('Phone number'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _commentCtrl,
                maxLines: 5,
                decoration: _inputDecoration('Comment'),
                validator: (val) {
                  if ((val?.trim() ?? '').isEmpty) {
                    return 'Kripya apna message likhein';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 145,
                height: 46,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF111111),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.zero,
                    ),
                  ),
                  onPressed: _isSending ? null : _submitForm,
                  child: _isSending
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                      : const Text(
                    'Send',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==================== POLICIES FROM SHOPIFY BACKEND (NO STATIC TEXT) ====================
class PolicyDetailPage extends StatefulWidget {
  final String title;
  final String policyKey;

  const PolicyDetailPage({
    super.key,
    required this.title,
    required this.policyKey,
  });

  @override
  State<PolicyDetailPage> createState() => _PolicyDetailPageState();
}

class _PolicyDetailPageState extends State<PolicyDetailPage> {
  late Future<String> _policyFuture;

  @override
  void initState() {
    super.initState();
    _policyFuture = _fetchPolicyText();
  }

  Future<void> _refreshPolicy() async {
    final future = _fetchPolicyText();
    setState(() {
      _policyFuture = future;
    });
    try {
      await future;
    } catch (_) {}
  }

  Future<String> _fetchPolicyText() async {
    final data = await ShopifyService.getShopPolicies();
    String? rawHtml;

    if (widget.policyKey == 'cookiesPage') {
      rawHtml = data['cookiesPage']?['body']?.toString();
    } else {
      rawHtml = data['shop']?[widget.policyKey]?['body']?.toString();
    }

    if (rawHtml == null || rawHtml.trim().isEmpty) {
      throw Exception('Policy content backend par empty hai.');
    }
    return _stripHtml(rawHtml);
  }

  String _stripHtml(String input) {
    return input
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'</h[1-6]>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'</li>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '• ')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          widget.title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0.5,
      ),
      body: FutureBuilder<String>(
        future: _policyFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: _brandOrange),
            );
          }

          if (snapshot.hasError) {
            return RefreshIndicator(
              color: _brandOrange,
              onRefresh: _refreshPolicy,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 120),
                  Text(
                    snapshot.error
                        .toString()
                        .replaceFirst('Exception: ', ''),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red, fontSize: 13.5),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: _brandOrange,
                      ),
                      onPressed: _refreshPolicy,
                      child: const Text('Retry'),
                    ),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            color: _brandOrange,
            onRefresh: _refreshPolicy,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Text(
                snapshot.data ?? '',
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: Color(0xFF374151),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}