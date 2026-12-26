import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../auth/auth_manager.dart';

const Color _brandOrange = Color(0xFFFF4D00);
const String _storeSupportEmail = 'developer.mayurpatel@gmail.com';
const String _web3FormsAccessKey = '350f83ac-13c6-48a9-bc8b-043a18badd6a';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Future<void> _refreshProfile() async {
    await AuthManager.instance.refreshTokenIfNeeded();
    if (mounted) {
      setState(() {});
    }
  }

  String _readPhone(AuthManager auth) {
    final dyn = auth as dynamic;
    try {
      final val = dyn.phone?.toString().trim() ?? '';
      if (val.isNotEmpty) return val;
    } catch (_) {}
    try {
      final val = dyn.phoneNumber?.toString().trim() ?? '';
      if (val.isNotEmpty) return val;
    } catch (_) {}
    return '';
  }

  String _encodeQueryParameters(Map<String, String> params) {
    return params.entries
        .map(
          (e) =>
      '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}',
    )
        .join('&');
  }

  Future<void> _showDeleteAccountDialog(
      BuildContext context,
      AuthManager auth,
      ) async {
    final email = auth.email.trim();
    final phone = _readPhone(auth);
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
                  'Do you want to send a request to the store to delete your account?',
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
                if (phone.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Text(
                    'Mobile No',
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
                      phone,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Message / Reason (Optional)',
                    hintText: 'State the reason for deleting your account...',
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
    if (phone.isNotEmpty) {
      bodyBuffer.writeln('Mobile No: $phone');
    }
    if (hasName) {
      bodyBuffer.writeln('Customer Name: $rawName');
    }
    if (reasonText.isNotEmpty) {
      bodyBuffer.writeln('Reason: $reasonText');
    }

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
            'phone': phone,
            'message': bodyBuffer.toString(),
          }),
        );
        final decoded = jsonDecode(res.body);
        if (!context.mounted) return;
        if (res.statusCode == 200 && decoded['success'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'The account deletion request has been sent to the store.',
              ),
              backgroundColor: Colors.green,
            ),
          );
          return;
        }
      } catch (_) {}
    }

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
              ? 'The account deletion request email is ready. Please send it using your email app.'
              : 'The email could not be sent. Please contact $_storeSupportEmail.',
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
        final hasName = rawName.isNotEmpty && rawName.toLowerCase() != 'customer';
        final email =
        auth.email.trim().isNotEmpty ? auth.email.trim() : 'Not available';
        final phone = _readPhone(auth);
        final phoneDisplay = phone.isNotEmpty ? phone : 'Not available';

        return Scaffold(
          backgroundColor: const Color(0xFFF7F7F7),
          appBar: AppBar(
            title: const Text(
              'My Profile',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
          ),
          body: RefreshIndicator(
            color: _brandOrange,
            onRefresh: _refreshProfile,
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Account Details',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (hasName) ...[
                        Row(
                          children: [
                            const Icon(
                              Icons.person_outline,
                              color: _brandOrange,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Name: $rawName',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                      Row(
                        children: [
                          const Icon(Icons.email_outlined, color: _brandOrange),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Email: $email',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(Icons.phone_outlined, color: _brandOrange),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Mobile No: $phoneDisplay',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (auth.isLoggedIn) ...[
                  const SizedBox(height: 16),
                  Card(
                    color: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: Color(0xFFEEEEEE)),
                    ),
                    child: ListTile(
                      leading: const Icon(
                        Icons.delete_forever_outlined,
                        color: Colors.red,
                      ),
                      title: const Text(
                        'Delete Account',
                        style: TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right, color: Colors.red),
                      onTap: () => _showDeleteAccountDialog(context, auth),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}