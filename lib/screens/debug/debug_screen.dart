// lib/screens/debug/debug_screen.dart
// Debug-only, read-only. Not routed or linked in release builds.
// Developed by Sir Enocks — Cor Technologies

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';

class DebugScreen extends StatelessWidget {
  const DebugScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.red,
        foregroundColor: Colors.white,
        title: const Text('Debug (debug builds only)'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _row('logged in', user == null ? 'no' : 'yes'),
          if (user != null) ...[
            _row('user.userId', user.userId),
            _row('user.role', user.role),
            _row('isAdmin', '${auth.isAdmin}'),
            _row('isNationalAdmin', '${auth.isNationalAdmin}'),
            _row('isSubscribed', '${user.isSubscribed}'),
            _row('hasPremiumAccess', '${user.hasPremiumAccess}'),
          ],
        ],
      ),
    );
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
                width: 150,
                child: Text(k,
                    style: const TextStyle(fontWeight: FontWeight.w600))),
            Expanded(child: Text(v)),
          ],
        ),
      );
}
