// lib/widgets/terms_gate.dart
// Developed by Sir Enocks — Cor Technologies
// Asks a logged-in user to accept the current Terms and Privacy Policy if they
// have not accepted this version yet (existing users, or after you change
// TermsConfig.version).

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/terms_config.dart';
import '../providers/auth_provider.dart';
import '../services/database_service.dart';

class TermsGate extends StatefulWidget {
  final Widget child;
  const TermsGate({super.key, required this.child});

  @override
  State<TermsGate> createState() => _TermsGateState();
}

class _TermsGateState extends State<TermsGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    if (!mounted) return;
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    String? accepted;
    try {
      accepted = await DatabaseService().getUserTermsVersion(user.userId);
    } catch (_) {
      return;
    }
    if (accepted == TermsConfig.version || !mounted) return;

    final agreed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Terms and Privacy Policy'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                  'To keep using AgricAssist ZW, please read and accept our '
                  'Terms and Conditions and Privacy Policy.'),
              const SizedBox(height: 8),
              _link('Read the Terms and Conditions', TermsConfig.termsUrl),
              _link('Read the Privacy Policy', TermsConfig.privacyUrl),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Log out'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('I agree'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;

    if (agreed == true) {
      try {
        await DatabaseService()
            .setUserTermsAccepted(user.userId, TermsConfig.version);
      } catch (_) {}
    } else {
      await context.read<AuthProvider>().logout();
      if (mounted) Navigator.of(context).pushReplacementNamed('/login');
    }
  }

  Widget _link(String label, String url) => TextButton(
        style: TextButton.styleFrom(
          minimumSize: Size.zero,
          padding: const EdgeInsets.symmetric(vertical: 6),
          alignment: Alignment.centerLeft,
        ),
        onPressed: () =>
            launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        child: Text(label),
      );

  @override
  Widget build(BuildContext context) => widget.child;
}
