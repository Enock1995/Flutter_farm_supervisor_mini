// lib/screens/admin/ai_settings_screen.dart
// Developed by Sir Enocks — Cor Technologies
// National admin only: paste free API keys on THIS phone and test each provider.

import 'package:flutter/material.dart';
import '../../constants/app_theme.dart';
import '../../services/ai_gateway.dart';
import '../../services/ai_keys.dart';
import '../../services/ai_quota.dart';
import '../../services/ai_types.dart';

class AiSettingsScreen extends StatefulWidget {
  const AiSettingsScreen({super.key});

  @override
  State<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends State<AiSettingsScreen> {
  final Map<String, TextEditingController> _ctrls = {};
  final Map<String, String> _source = {};
  List<AiProviderTest>? _results;
  bool _testing = false;
  int _remaining = 0;

  @override
  void initState() {
    super.initState();
    for (final c in AiGateway.clients) {
      _ctrls[c.id] = TextEditingController();
    }
    _refresh();
  }

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _refresh() async {
    for (final c in AiGateway.clients) {
      _source[c.id] = await AiKeys.source(c.id);
    }
    _remaining = await AiQuota.remainingToday();
    if (mounted) setState(() {});
  }

  Future<void> _save(AiClient c) async {
    final text = _ctrls[c.id]!.text.trim();
    if (text.isEmpty) return;
    await AiKeys.set(c.id, text);
    AiGateway.resetCaches();
    _ctrls[c.id]!.clear();
    await _refresh();
    _toast('${c.label} key saved on this phone.');
  }

  Future<void> _clear(AiClient c) async {
    await AiKeys.set(c.id, '');
    AiGateway.resetCaches();
    await _refresh();
    _toast('Saved ${c.label} key removed.');
  }

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _results = null;
    });
    final r = await AiGateway.testAll();
    if (!mounted) return;
    setState(() {
      _testing = false;
      _results = r;
    });
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  String _sourceLabel(String? s) {
    switch (s) {
      case 'saved':
        return 'Key saved on this phone';
      case 'build':
        return 'Key built into the app';
      default:
        return 'No key';
    }
  }

  @override
  Widget build(BuildContext context) {
    final small = ElevatedButton.styleFrom(minimumSize: const Size(0, 44));
    return Scaffold(
      appBar: AppBar(title: const Text('AI settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'The app tries these free providers in order and uses the next one '
            'if a provider is busy or fails. You only need one key, but more '
            'keys make AI more reliable. Keys saved here stay on this phone '
            'only. For farmers\' phones, put the keys in env.json when you '
            'build the app (see docs/AI_SETUP.md).',
            style: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: 6),
          Text('AI answers left today on this phone: $_remaining of '
              '${AiQuota.dailyLimit}',
              style: AppTextStyles.bodySmall),
          const SizedBox(height: 14),
          for (final c in AiGateway.clients) ...[
            Container(
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.label,
                      style: AppTextStyles.body
                          .copyWith(fontWeight: FontWeight.w700)),
                  Text(_sourceLabel(_source[c.id]),
                      style: AppTextStyles.caption.copyWith(
                          color: _source[c.id] == 'none'
                              ? AppColors.warning
                              : AppColors.success)),
                  Text('Get a free key: ${c.signupHint}',
                      style: AppTextStyles.caption),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _ctrls[c.id],
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                        labelText: 'Paste API key here'),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: ElevatedButton(
                          style: small,
                          onPressed: () => _save(c),
                          child: const Text('Save key')),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 44)),
                          onPressed:
                              _source[c.id] == 'saved' ? () => _clear(c) : null,
                          child: const Text('Remove')),
                    ),
                  ]),
                ],
              ),
            ),
          ],
          ElevatedButton.icon(
            onPressed: _testing ? null : _test,
            icon: const Icon(Icons.bolt),
            label: Text(_testing ? 'Testing…' : 'Test all providers'),
          ),
          const SizedBox(height: 12),
          if (_testing) const Center(child: CircularProgressIndicator()),
          if (_results != null)
            for (final r in _results!)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: (r.ok
                          ? AppColors.success
                          : (r.hasKey ? AppColors.error : AppColors.warning))
                      .withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${r.ok ? '✅' : (r.hasKey ? '❌' : '➖')}  ${r.label}',
                        style: AppTextStyles.body
                            .copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    SelectableText(r.detail, style: AppTextStyles.bodySmall),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
