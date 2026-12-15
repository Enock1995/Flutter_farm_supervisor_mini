// lib/widgets/security_question_card.dart
// Developed by Sir Enocks — Cor Technologies
// Lets a logged-in user set or change the security question used for
// password recovery (needed for accounts created before DB v4).

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_theme.dart';
import '../providers/auth_provider.dart';

class SecurityQuestionCard extends StatefulWidget {
  final String phone;
  const SecurityQuestionCard({super.key, required this.phone});

  @override
  State<SecurityQuestionCard> createState() => _SecurityQuestionCardState();
}

class _SecurityQuestionCardState extends State<SecurityQuestionCard> {
  static const List<String> _questions = [
    "What is your mother's maiden name?",
    "What was the name of your first school?",
    "What is the name of the town where you were born?",
    "What was the name of your childhood pet?",
    "What is your oldest sibling's middle name?",
    "What street did you grow up on?",
    "What was your childhood nickname?",
  ];

  late Future<String?> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = context.read<AuthProvider>().getSecurityQuestion(widget.phone);
  }

  Future<void> _openDialog() async {
    final pwCtrl = TextEditingController();
    final ansCtrl = TextEditingController();
    String? selected;
    String? error;
    bool saving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Password recovery question'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: pwCtrl,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'Current password'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selected,
                  isExpanded: true,
                  decoration:
                      const InputDecoration(labelText: 'Security question'),
                  items: _questions
                      .map((q) => DropdownMenuItem(
                          value: q,
                          child: Text(q, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (v) => setD(() => selected = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ansCtrl,
                  decoration: const InputDecoration(labelText: 'Your answer'),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(error!,
                        style: const TextStyle(
                            color: AppColors.error, fontSize: 12)),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: saving
                  ? null
                  : () async {
                      if (pwCtrl.text.isEmpty ||
                          selected == null ||
                          ansCtrl.text.trim().length < 2) {
                        setD(() => error =
                            'Fill in all fields (answer: at least 2 characters).');
                        return;
                      }
                      setD(() => saving = true);
                      final ok = await context
                          .read<AuthProvider>()
                          .setSecurityQuestion(widget.phone, pwCtrl.text,
                              selected!, ansCtrl.text);
                      if (!ctx.mounted) return;
                      if (ok) {
                        Navigator.pop(ctx, true);
                      } else {
                        setD(() {
                          saving = false;
                          error = 'Current password is incorrect.';
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      setState(_load);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Security question saved.'),
        backgroundColor: AppColors.success,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        final hasQuestion = (snap.data ?? '').isNotEmpty;
        final color = hasQuestion ? AppColors.success : AppColors.warning;
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color.withOpacity(0.07),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Row(
            children: [
              Icon(hasQuestion ? Icons.lock_reset : Icons.warning_amber_rounded,
                  color: color, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Password recovery',
                        style: AppTextStyles.body.copyWith(
                            fontWeight: FontWeight.w700, color: color)),
                    Text(
                      hasQuestion
                          ? 'Security question is set.'
                          : 'Not set. Set one so you can recover a lost password.',
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: _openDialog,
                child: Text(hasQuestion ? 'Change' : 'Set now'),
              ),
            ],
          ),
        );
      },
    );
  }
}
