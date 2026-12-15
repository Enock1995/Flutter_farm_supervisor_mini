// lib/widgets/ai_settings_tile.dart
// Developed by Sir Enocks — Cor Technologies
// Profile entry for the national admin to open the AI settings screen.

import 'package:flutter/material.dart';
import '../constants/app_theme.dart';
import '../screens/admin/ai_settings_screen.dart';

class AiSettingsTile extends StatelessWidget {
  const AiSettingsTile({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.info.withOpacity(0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.info.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.smart_toy_outlined, color: AppColors.info, size: 28),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('AI settings (admin)',
                    style: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w700, color: AppColors.info)),
                Text('Add free AI keys and test the providers.',
                    style: AppTextStyles.bodySmall),
              ],
            ),
          ),
          TextButton(
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const AiSettingsScreen())),
            child: const Text('Open'),
          ),
        ],
      ),
    );
  }
}
