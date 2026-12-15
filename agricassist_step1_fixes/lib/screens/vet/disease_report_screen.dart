// lib/screens/vet/disease_report_screen.dart
// Developed by Sir Enocks Cor Technologies
// Report sick animals and disease outbreaks

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../constants/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../models/vet_model.dart';
import '../../services/vet_database_service.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/primary_button.dart';

class DiseaseReportScreen extends StatefulWidget {
  const DiseaseReportScreen({super.key});

  @override
  State<DiseaseReportScreen> createState() => _DiseaseReportScreenState();
}

class _DiseaseReportScreenState extends State<DiseaseReportScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final _animalCountCtrl = TextEditingController();
  final _symptomsCtrl = TextEditingController();
  final _durationCtrl = TextEditingController();
  final _additionalNotesCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();

  // Dropdown values
  String _animalType = 'cattle';
  String _severityLevel = 'moderate';
  bool _isContagious = false;
  bool _hasDeaths = false;

  bool _isSubmitting = false;
  List<DiseaseReport> _myReports = [];
  List<DiseaseReport> _areaReports = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadReports();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _animalCountCtrl.dispose();
    _symptomsCtrl.dispose();
    _durationCtrl.dispose();
    _additionalNotesCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadReports() async {
    setState(() => _loading = true);

    try {
      final user = context.read<AuthProvider>().user;
      if (user == null) return;

      // Load farmer's own reports
      final myReports = await VetDatabaseService.getReportsByFarmer(user.userId);

      // Load reports in the same district (for awareness)
      final areaReports = await VetDatabaseService.getReportsByDistrict(user.district);

      if (mounted) {
        setState(() {
          _myReports = myReports;
          _areaReports = areaReports.where((r) => r.farmerId != user.userId).toList();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _submitReport() async {
    if (!_formKey.currentState!.validate()) {
      _showError('Please fill in all required fields');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final user = context.read<AuthProvider>().user!;

      final report = DiseaseReport(
        farmerId: user.userId,
        farmerName: user.fullName,
        farmerPhone: user.phone,
        animalType: _animalType,
        animalCount: int.tryParse(_animalCountCtrl.text.trim()) ?? 1,
        symptoms: _symptomsCtrl.text.trim(),
        duration: _durationCtrl.text.trim(),
        severityLevel: _severityLevel,
        isContagious: _isContagious,
        hasDeaths: _hasDeaths,
        location: _locationCtrl.text.trim().isEmpty ? user.ward : _locationCtrl.text.trim(),
        district: user.district,
        province: user.province,
        additionalNotes: _additionalNotesCtrl.text.trim(),
        status: 'pending',
        createdAt: DateTime.now().toIso8601String(),
      );

      await VetDatabaseService.createDiseaseReport(report);

      if (!mounted) return;

      // Clear form
      _formKey.currentState!.reset();
      _animalCountCtrl.clear();
      _symptomsCtrl.clear();
      _durationCtrl.clear();
      _additionalNotesCtrl.clear();
      _locationCtrl.clear();

      setState(() {
        _animalType = 'cattle';
        _severityLevel = 'moderate';
        _isContagious = false;
        _hasDeaths = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Disease report saved to your records.'),
          backgroundColor: AppColors.success,
          duration: Duration(seconds: 5),
        ),
      );

      // Reload reports
      _loadReports();

      // Switch to My Reports tab
      _tabController.animateTo(1);
    } catch (e) {
      _showError('Error submitting report: $e');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Disease Reporting'),
        backgroundColor: AppColors.error,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          tabs: const [
            Tab(icon: Icon(Icons.add_circle_outline), text: 'Report Disease'),
            Tab(icon: Icon(Icons.assignment), text: 'My Reports'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadReports,
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildReportForm(),
          _buildMyReportsTab(),
        ],
      ),
    );
  }

  Widget _buildReportForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Emergency banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.error.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.error.withOpacity(0.3), width: 2),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber, color: AppColors.error, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'URGENT: Report Sick Animals',
                          style: AppTextStyles.body.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.error,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Early reporting helps prevent disease spread and saves lives. '
                          'This report is saved on this device. For urgent cases, contact your nearest District Veterinary Office.',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Animal Information
            Text('Animal Information', style: AppTextStyles.heading3),
            const SizedBox(height: 16),

            // Animal Type
            DropdownButtonFormField<String>(
              value: _animalType,
              decoration: InputDecoration(
                labelText: 'Animal Type *',
                prefixIcon: const Icon(Icons.pets_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              items: AnimalType.values.map((type) {
                return DropdownMenuItem(
                  value: type.value,
                  child: Row(
                    children: [
                      Text(type.emoji, style: const TextStyle(fontSize: 20)),
                      const SizedBox(width: 8),
                      Text(type.label),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() => _animalType = val);
                }
              },
            ),
            const SizedBox(height: 16),

            // Number of Affected Animals
            CustomTextField(
              controller: _animalCountCtrl,
              label: 'Number of Affected Animals *',
              hint: 'e.g., 5',
              prefixIcon: Icons.numbers,
              keyboardType: TextInputType.number,
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return 'Number of animals is required';
                }
                final count = int.tryParse(val.trim());
                if (count == null || count < 1) {
                  return 'Please enter a valid number';
                }
                return null;
              },
            ),
            const SizedBox(height: 24),

            // Symptoms & Severity
            Text('Symptoms & Severity', style: AppTextStyles.heading3),
            const SizedBox(height: 16),

            // Symptoms
            CustomTextField(
              controller: _symptomsCtrl,
              label: 'Observed Symptoms *',
              hint: 'e.g., High fever, loss of appetite, difficulty breathing, discharge from eyes/nose',
              prefixIcon: Icons.local_hospital_outlined,
              maxLines: 4,
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return 'Symptoms are required';
                }
                if (val.trim().length < 10) {
                  return 'Please provide more detailed symptoms';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Duration
            CustomTextField(
              controller: _durationCtrl,
              label: 'How Long Have Animals Been Sick? *',
              hint: 'e.g., 3 days, 1 week',
              prefixIcon: Icons.access_time,
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return 'Duration is required';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Severity Level
            DropdownButtonFormField<String>(
              value: _severityLevel,
              decoration: InputDecoration(
                labelText: 'Severity Level *',
                prefixIcon: const Icon(Icons.priority_high_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'mild',
                  child: Row(
                    children: [
                      Icon(Icons.circle, color: Colors.yellow, size: 16),
                      SizedBox(width: 8),
                      Text('Mild - Animals still eating/drinking'),
                    ],
                  ),
                ),
                DropdownMenuItem(
                  value: 'moderate',
                  child: Row(
                    children: [
                      Icon(Icons.circle, color: Colors.orange, size: 16),
                      SizedBox(width: 8),
                      Text('Moderate - Reduced activity'),
                    ],
                  ),
                ),
                DropdownMenuItem(
                  value: 'severe',
                  child: Row(
                    children: [
                      Icon(Icons.circle, color: Colors.red, size: 16),
                      SizedBox(width: 8),
                      Text('Severe - Critical condition'),
                    ],
                  ),
                ),
              ],
              onChanged: (val) {
                if (val != null) {
                  setState(() => _severityLevel = val);
                }
              },
            ),
            const SizedBox(height: 24),

            // Additional Information
            Text('Additional Information', style: AppTextStyles.heading3),
            const SizedBox(height: 16),

            // Contagious checkbox
            CheckboxListTile(
              title: Text(
                'Is this disease spreading to other animals?',
                style: AppTextStyles.body,
              ),
              subtitle: Text(
                'Check if multiple animals are showing symptoms',
                style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
              ),
              value: _isContagious,
              onChanged: (val) {
                setState(() => _isContagious = val ?? false);
              },
              activeColor: AppColors.error,
              controlAffinity: ListTileControlAffinity.leading,
            ),

            // Deaths checkbox
            CheckboxListTile(
              title: Text(
                'Have any animals died?',
                style: AppTextStyles.body,
              ),
              subtitle: Text(
                'This helps assess severity',
                style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
              ),
              value: _hasDeaths,
              onChanged: (val) {
                setState(() => _hasDeaths = val ?? false);
              },
              activeColor: AppColors.error,
              controlAffinity: ListTileControlAffinity.leading,
            ),
            const SizedBox(height: 16),

            // Location
            CustomTextField(
              controller: _locationCtrl,
              label: 'Specific Location (Optional)',
              hint: 'e.g., Ward 5, Village A',
              prefixIcon: Icons.location_on_outlined,
            ),
            const SizedBox(height: 16),

            // Additional Notes
            CustomTextField(
              controller: _additionalNotesCtrl,
              label: 'Additional Notes (Optional)',
              hint: 'Any other relevant information...',
              prefixIcon: Icons.notes_outlined,
              maxLines: 4,
            ),
            const SizedBox(height: 32),

            // Warning for severe cases
            if (_severityLevel == 'severe' || _hasDeaths) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.error),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.emergency, color: AppColors.error),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'CRITICAL: Suspected notifiable disease (e.g. anthrax, foot and mouth)? Report it immediately to your nearest District Veterinary Office.',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Submit Button
           // CORRECT:
ElevatedButton.icon(
  onPressed: _isSubmitting ? null : _submitReport,
  icon: const Icon(Icons.send_outlined),
  label: const Text('Submit Report'),
  style: ElevatedButton.styleFrom(
    backgroundColor: AppColors.error,
    foregroundColor: Colors.white,
    padding: const EdgeInsets.symmetric(vertical: 16),
    minimumSize: const Size(double.infinity, 50),
  ),
),
            const SizedBox(height: 16),

            // Info text
            Text(
              'Your report will be sent to all verified veterinary officers in your district. '
              'You will receive updates on your report status.',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildMyReportsTab() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: _loadReports,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // My Reports Section
          Text('My Reports', style: AppTextStyles.heading3),
          const SizedBox(height: 12),

          if (_myReports.isEmpty)
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.divider),
              ),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.assignment_outlined, size: 48, color: AppColors.textHint),
                    const SizedBox(height: 12),
                    Text(
                      'No reports submitted yet',
                      style: AppTextStyles.body.copyWith(color: AppColors.textHint),
                    ),
                  ],
                ),
              ),
            )
          else
            ...(_myReports.map((report) => _buildReportCard(report, isMyReport: true))),

          const SizedBox(height: 24),

          // Area Reports Section (for awareness)
          if (_areaReports.isNotEmpty) ...[
            Row(
              children: [
                const Icon(Icons.info_outline, color: AppColors.warning, size: 20),
                const SizedBox(width: 8),
                Text('Disease Alerts in Your Area', style: AppTextStyles.heading3),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Be aware of diseases reported by other farmers in ${context.read<AuthProvider>().user?.district ?? 'your area'}',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            ...(_areaReports.take(5).map((report) => _buildReportCard(report, isMyReport: false))),
          ],
        ],
      ),
    );
  }

  Widget _buildReportCard(DiseaseReport report, {required bool isMyReport}) {
    final statusColor = _getStatusColor(report.status);
    final severityColor = _getSeverityColor(report.severityLevel);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: report.severityLevel == 'severe' ? AppColors.error.withOpacity(0.3) : AppColors.divider,
          width: report.severityLevel == 'severe' ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Text(
                AnimalType.fromValue(report.animalType).emoji,
                style: const TextStyle(fontSize: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${AnimalType.fromValue(report.animalType).label} - ${report.animalCount} animal(s)',
                      style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    if (!isMyReport)
                      Text(
                        report.farmerName,
                        style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
                      ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      report.status.toUpperCase(),
                      style: AppTextStyles.caption.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatDate(report.createdAt),
                    style: AppTextStyles.caption.copyWith(color: AppColors.textHint),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Severity & Duration
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: severityColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 12, color: severityColor),
                    const SizedBox(width: 4),
                    Text(
                      report.severityLevel.toUpperCase(),
                      style: AppTextStyles.caption.copyWith(
                        color: severityColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Duration: ${report.duration}',
                style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Symptoms
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Symptoms:',
                  style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(report.symptoms, style: AppTextStyles.bodySmall),
              ],
            ),
          ),

          // Warnings
          if (report.isContagious || report.hasDeaths) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (report.isContagious)
                  Chip(
                    avatar: const Icon(Icons.warning, size: 16, color: AppColors.error),
                    label: const Text('CONTAGIOUS'),
                    backgroundColor: AppColors.error.withOpacity(0.1),
                    labelStyle: AppTextStyles.caption.copyWith(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if (report.hasDeaths)
                  Chip(
                    avatar: const Icon(Icons.dangerous, size: 16, color: AppColors.error),
                    label: const Text('DEATHS REPORTED'),
                    backgroundColor: AppColors.error.withOpacity(0.1),
                    labelStyle: AppTextStyles.caption.copyWith(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ],

          // Vet Response (if available)
          if (isMyReport && report.vetResponse.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF2E7D32).withOpacity(0.05),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF2E7D32).withOpacity(0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.medical_services, size: 16, color: Color(0xFF2E7D32)),
                      const SizedBox(width: 6),
                      Text(
                        'Vet Response:',
                        style: AppTextStyles.caption.copyWith(
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF2E7D32),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(report.vetResponse, style: AppTextStyles.bodySmall),
                  if (report.respondedBy.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '- Dr. ${report.respondedBy}',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return AppColors.warning;
      case 'investigating':
        return AppColors.info;
      case 'resolved':
        return AppColors.success;
      default:
        return AppColors.textHint;
    }
  }

  Color _getSeverityColor(String severity) {
    switch (severity) {
      case 'mild':
        return Colors.yellow.shade700;
      case 'moderate':
        return Colors.orange;
      case 'severe':
        return AppColors.error;
      default:
        return AppColors.textHint;
    }
  }

  String _formatDate(String isoDate) {
    try {
      final date = DateTime.parse(isoDate);
      final now = DateTime.now();
      final diff = now.difference(date);

      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${date.day}/${date.month}/${date.year}';
    } catch (_) {
      return isoDate;
    }
  }
}
