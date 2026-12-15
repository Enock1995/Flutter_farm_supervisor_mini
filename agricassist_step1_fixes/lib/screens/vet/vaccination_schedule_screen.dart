// lib/screens/vet/vaccination_schedule_screen.dart
// Developed by Sir Enocks Cor Technologies
// Track and schedule animal vaccinations

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../constants/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../models/vet_model.dart';
import '../../services/vet_database_service.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/primary_button.dart';

class VaccinationScheduleScreen extends StatefulWidget {
  const VaccinationScheduleScreen({super.key});

  @override
  State<VaccinationScheduleScreen> createState() => _VaccinationScheduleScreenState();
}

class _VaccinationScheduleScreenState extends State<VaccinationScheduleScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final _animalIdCtrl = TextEditingController();
  final _animalCountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  // Dropdown values
  String _animalType = 'cattle';
  String _vaccineName = 'FMD';
  DateTime _scheduledDate = DateTime.now().add(const Duration(days: 7));

  bool _isSubmitting = false;
  List<VaccinationRecord> _upcomingVaccinations = [];
  List<VaccinationRecord> _completedVaccinations = [];
  List<VaccinationRecord> _overdueVaccinations = [];
  bool _loading = true;

  // Common vaccinations by animal type
  static const Map<String, List<Map<String, String>>> _vaccinationsByAnimal = {
    'cattle': [
      {'value': 'FMD', 'label': 'Foot and Mouth Disease (FMD)', 'frequency': 'Every 6 months'},
      {'value': 'Anthrax', 'label': 'Anthrax', 'frequency': 'Annually'},
      {'value': 'Blackleg', 'label': 'Blackleg (Clostridial)', 'frequency': 'Annually'},
      {'value': 'Brucellosis', 'label': 'Brucellosis', 'frequency': 'Once (heifers)'},
      {'value': 'Lumpy_Skin', 'label': 'Lumpy Skin Disease', 'frequency': 'Annually'},
    ],
    'goats': [
      {'value': 'PPR', 'label': 'Peste des Petits Ruminants (PPR)', 'frequency': 'Annually'},
      {'value': 'Anthrax', 'label': 'Anthrax', 'frequency': 'Annually'},
      {'value': 'Enterotoxaemia', 'label': 'Enterotoxaemia', 'frequency': 'Every 6 months'},
      {'value': 'Rabies', 'label': 'Rabies', 'frequency': 'Annually'},
    ],
    'sheep': [
      {'value': 'PPR', 'label': 'Peste des Petits Ruminants (PPR)', 'frequency': 'Annually'},
      {'value': 'Anthrax', 'label': 'Anthrax', 'frequency': 'Annually'},
      {'value': 'Enterotoxaemia', 'label': 'Enterotoxaemia', 'frequency': 'Every 6 months'},
      {'value': 'Sheep_Pox', 'label': 'Sheep Pox', 'frequency': 'Annually'},
    ],
    'poultry': [
      {'value': 'Newcastle', 'label': 'Newcastle Disease', 'frequency': 'Every 3-4 months'},
      {'value': 'Gumboro', 'label': 'Gumboro (IBD)', 'frequency': 'At 14-21 days'},
      {'value': 'Fowl_Pox', 'label': 'Fowl Pox', 'frequency': 'At 8-10 weeks'},
      {'value': 'Marek', 'label': 'Marek\'s Disease', 'frequency': 'Day 1 (chicks)'},
    ],
    'pigs': [
      {'value': 'Erysipelas', 'label': 'Erysipelas', 'frequency': 'Every 6 months'},
      {'value': 'Parvovirus', 'label': 'Parvovirus', 'frequency': 'Pre-breeding'},
      {'value': 'Anthrax', 'label': 'Anthrax', 'frequency': 'Annually'},
    ],
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadVaccinations();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _animalIdCtrl.dispose();
    _animalCountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadVaccinations() async {
    setState(() => _loading = true);

    try {
      final user = context.read<AuthProvider>().user;
      if (user == null) return;

      final allVaccinations = await VetDatabaseService.getVaccinationsByFarmer(user.userId);

      final now = DateTime.now();
      final upcoming = <VaccinationRecord>[];
      final completed = <VaccinationRecord>[];
      final overdue = <VaccinationRecord>[];

      for (final vacc in allVaccinations) {
        if (vacc.status == 'completed') {
          completed.add(vacc);
        } else {
          final schedDate = DateTime.parse(vacc.scheduledDate);
          if (schedDate.isBefore(now)) {
            overdue.add(vacc);
          } else {
            upcoming.add(vacc);
          }
        }
      }

      // Sort by date
      upcoming.sort((a, b) => DateTime.parse(a.scheduledDate).compareTo(DateTime.parse(b.scheduledDate)));
      overdue.sort((a, b) => DateTime.parse(a.scheduledDate).compareTo(DateTime.parse(b.scheduledDate)));
      completed.sort((a, b) => DateTime.parse(b.vaccinatedDate ?? b.scheduledDate).compareTo(DateTime.parse(a.vaccinatedDate ?? a.scheduledDate)));

      if (mounted) {
        setState(() {
          _upcomingVaccinations = upcoming;
          _completedVaccinations = completed;
          _overdueVaccinations = overdue;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _scheduleVaccination() async {
    if (!_formKey.currentState!.validate()) {
      _showError('Please fill in all required fields');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final user = context.read<AuthProvider>().user!;

      final vaccination = VaccinationRecord(
        farmerId: user.userId,
        farmerName: user.fullName,
        animalType: _animalType,
        animalId: _animalIdCtrl.text.trim(),
        animalCount: int.tryParse(_animalCountCtrl.text.trim()) ?? 1,
        vaccineName: _vaccineName,
        scheduledDate: _scheduledDate.toIso8601String(),
        status: 'scheduled',
        notes: _notesCtrl.text.trim(),
        district: user.district,
        createdAt: DateTime.now().toIso8601String(),
      );

      await VetDatabaseService.createVaccinationRecord(vaccination);

      if (!mounted) return;

      // Clear form
      _formKey.currentState!.reset();
      _animalIdCtrl.clear();
      _animalCountCtrl.clear();
      _notesCtrl.clear();
      setState(() {
        _scheduledDate = DateTime.now().add(const Duration(days: 7));
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Vaccination scheduled successfully!'),
          backgroundColor: AppColors.success,
        ),
      );

      // Reload vaccinations
      _loadVaccinations();

      // Switch to Upcoming tab
      _tabController.animateTo(0);
    } catch (e) {
      _showError('Error scheduling vaccination: $e');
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

  List<Map<String, String>> _getVaccinesForAnimalType(String animalType) {
    final key = animalType == 'chickens' ? 'poultry' : animalType;
    return _vaccinationsByAnimal[key] ?? [];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Vaccination Schedule'),
        backgroundColor: Colors.purple,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          tabs: [
            Tab(
              icon: Badge(
                isLabelVisible: _upcomingVaccinations.isNotEmpty,
                label: Text('${_upcomingVaccinations.length}'),
                child: const Icon(Icons.upcoming),
              ),
              text: 'Upcoming',
            ),
            Tab(
              icon: Badge(
                isLabelVisible: _overdueVaccinations.isNotEmpty,
                label: Text('${_overdueVaccinations.length}'),
                backgroundColor: AppColors.error,
                child: const Icon(Icons.warning),
              ),
              text: 'Overdue',
            ),
            const Tab(icon: Icon(Icons.check_circle), text: 'Completed'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadVaccinations,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildUpcomingTab(),
                _buildOverdueTab(),
                _buildCompletedTab(),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showScheduleDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Schedule'),
        backgroundColor: Colors.purple,
      ),
    );
  }

  Widget _buildUpcomingTab() {
    if (_upcomingVaccinations.isEmpty) {
      return _EmptyState(
        icon: Icons.event_available,
        title: 'No Upcoming Vaccinations',
        message: 'Schedule vaccinations to keep your animals healthy and protected.',
      );
    }

    return RefreshIndicator(
      onRefresh: _loadVaccinations,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _upcomingVaccinations.length,
        itemBuilder: (context, index) {
          return _buildVaccinationCard(_upcomingVaccinations[index], isUpcoming: true);
        },
      ),
    );
  }

  Widget _buildOverdueTab() {
    return RefreshIndicator(
      onRefresh: _loadVaccinations,
      child: _overdueVaccinations.isEmpty
          ? _EmptyState(
              icon: Icons.check_circle_outline,
              title: 'No Overdue Vaccinations',
              message: 'Great! All vaccinations are on schedule.',
            )
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  color: AppColors.error.withOpacity(0.1),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber, color: AppColors.error),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '${_overdueVaccinations.length} vaccination(s) overdue. Please vaccinate as soon as possible.',
                          style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _overdueVaccinations.length,
                    itemBuilder: (context, index) {
                      return _buildVaccinationCard(_overdueVaccinations[index], isOverdue: true);
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildCompletedTab() {
    if (_completedVaccinations.isEmpty) {
      return _EmptyState(
        icon: Icons.vaccines,
        title: 'No Completed Vaccinations',
        message: 'Completed vaccinations will appear here.',
      );
    }

    return RefreshIndicator(
      onRefresh: _loadVaccinations,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _completedVaccinations.length,
        itemBuilder: (context, index) {
          return _buildVaccinationCard(_completedVaccinations[index], isCompleted: true);
        },
      ),
    );
  }

  Widget _buildVaccinationCard(
    VaccinationRecord vaccination, {
    bool isUpcoming = false,
    bool isOverdue = false,
    bool isCompleted = false,
  }) {
    final schedDate = DateTime.parse(vaccination.scheduledDate);
    final daysUntil = schedDate.difference(DateTime.now()).inDays;

    Color borderColor = AppColors.divider;
    if (isOverdue) borderColor = AppColors.error;
    if (isUpcoming && daysUntil <= 7) borderColor = AppColors.warning;
    if (isCompleted) borderColor = AppColors.success.withOpacity(0.3);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: isOverdue ? 2 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Text(
                AnimalType.fromValue(vaccination.animalType).emoji,
                style: const TextStyle(fontSize: 32),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vaccination.vaccineName,
                      style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${AnimalType.fromValue(vaccination.animalType).label} - ${vaccination.animalCount} animal(s)',
                      style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
                    ),
                    if (vaccination.animalId.isNotEmpty)
                      Text(
                        'ID: ${vaccination.animalId}',
                        style: AppTextStyles.caption.copyWith(color: AppColors.textHint),
                      ),
                  ],
                ),
              ),
              if (isCompleted)
                const Icon(Icons.check_circle, color: AppColors.success, size: 32)
              else if (isOverdue)
                const Icon(Icons.warning, color: AppColors.error, size: 32),
            ],
          ),
          const SizedBox(height: 12),

          // Date Info
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isOverdue
                  ? AppColors.error.withOpacity(0.1)
                  : isCompleted
                      ? AppColors.success.withOpacity(0.1)
                      : AppColors.background,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today,
                  size: 16,
                  color: isOverdue
                      ? AppColors.error
                      : isCompleted
                          ? AppColors.success
                          : AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isCompleted ? 'Vaccinated on:' : 'Scheduled for:',
                        style: AppTextStyles.caption,
                      ),
                      Text(
                        _formatFullDate(isCompleted && vaccination.vaccinatedDate != null
                            ? vaccination.vaccinatedDate!
                            : vaccination.scheduledDate),
                        style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                if (isUpcoming && !isOverdue && daysUntil >= 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: daysUntil <= 7 ? AppColors.warning.withOpacity(0.2) : AppColors.info.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      daysUntil == 0
                          ? 'TODAY'
                          : daysUntil == 1
                              ? 'Tomorrow'
                              : 'In $daysUntil days',
                      style: AppTextStyles.caption.copyWith(
                        color: daysUntil <= 7 ? AppColors.warning : AppColors.info,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else if (isOverdue)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.error.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${daysUntil.abs()} days overdue',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Notes
          if (vaccination.notes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.notes, size: 16, color: AppColors.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    vaccination.notes,
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          ],

          // Vet info (if vaccinated)
          if (isCompleted && vaccination.vaccinatedBy.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.medical_services, size: 16, color: Color(0xFF2E7D32)),
                const SizedBox(width: 8),
                Text(
                  'Vaccinated by: Dr. ${vaccination.vaccinatedBy}',
                  style: AppTextStyles.caption.copyWith(color: const Color(0xFF2E7D32)),
                ),
              ],
            ),
          ],

          // Actions
          if (!isCompleted) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _deleteVaccination(vaccination.id!),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Cancel'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _markAsCompleted(vaccination),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Mark Done'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showScheduleDialog() async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Schedule Vaccination'),
        content: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Animal Type
                DropdownButtonFormField<String>(
                  value: _animalType,
                  decoration: const InputDecoration(
                    labelText: 'Animal Type *',
                    prefixIcon: Icon(Icons.pets),
                  ),
                  items: AnimalType.values
                      .where((t) => _getVaccinesForAnimalType(t.value).isNotEmpty)
                      .map((type) {
                    return DropdownMenuItem(
                      value: type.value,
                      child: Row(
                        children: [
                          Text(type.emoji),
                          const SizedBox(width: 8),
                          Text(type.label),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _animalType = val;
                        // Reset vaccine to first option for new animal type
                        final vaccines = _getVaccinesForAnimalType(val);
                        if (vaccines.isNotEmpty) {
                          _vaccineName = vaccines.first['value']!;
                        }
                      });
                    }
                  },
                ),
                const SizedBox(height: 16),

                // Vaccine Name
                DropdownButtonFormField<String>(
                  value: _vaccineName,
                  decoration: const InputDecoration(
                    labelText: 'Vaccine *',
                    prefixIcon: Icon(Icons.vaccines),
                  ),
                  items: _getVaccinesForAnimalType(_animalType).map((vaccine) {
                    return DropdownMenuItem(
                      value: vaccine['value']!,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(vaccine['label']!),
                          Text(
                            vaccine['frequency']!,
                            style: AppTextStyles.caption.copyWith(color: AppColors.textHint),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _vaccineName = val);
                    }
                  },
                ),
                const SizedBox(height: 16),

                // Animal ID (optional)
                CustomTextField(
                  controller: _animalIdCtrl,
                  label: 'Animal ID (Optional)',
                  hint: 'e.g., Tag #123',
                  prefixIcon: Icons.tag,
                ),
                const SizedBox(height: 16),

                // Animal Count
                CustomTextField(
                  controller: _animalCountCtrl,
                  label: 'Number of Animals *',
                  hint: 'e.g., 10',
                  prefixIcon: Icons.numbers,
                  keyboardType: TextInputType.number,
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Required';
                    }
                    if (int.tryParse(val.trim()) == null) {
                      return 'Invalid number';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Scheduled Date
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_today),
                  title: const Text('Scheduled Date'),
                  subtitle: Text(_formatFullDate(_scheduledDate.toIso8601String())),
                  trailing: const Icon(Icons.edit),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: _scheduledDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (date != null) {
                      setState(() => _scheduledDate = date);
                    }
                  },
                ),
                const SizedBox(height: 16),

                // Notes
                CustomTextField(
                  controller: _notesCtrl,
                  label: 'Notes (Optional)',
                  hint: 'Additional information...',
                  prefixIcon: Icons.notes,
                  maxLines: 3,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: _isSubmitting
                ? null
                : () {
                    Navigator.pop(context);
                    _scheduleVaccination();
                  },
            child: const Text('Schedule'),
          ),
        ],
      ),
    );
  }

  Future<void> _markAsCompleted(VaccinationRecord vaccination) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mark as Completed'),
        content: const Text('Confirm that this vaccination has been administered?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await VetDatabaseService.updateVaccinationStatus(
          vaccination.id!,
          'completed',
          vaccinatedDate: DateTime.now().toIso8601String(),
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ Vaccination marked as completed!'),
              backgroundColor: AppColors.success,
            ),
          );
          _loadVaccinations();
        }
      } catch (e) {
        _showError('Error: $e');
      }
    }
  }

  Future<void> _deleteVaccination(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Vaccination'),
        content: const Text('Are you sure you want to cancel this scheduled vaccination?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await VetDatabaseService.deleteVaccination(id);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Vaccination cancelled'),
              backgroundColor: AppColors.warning,
            ),
          );
          _loadVaccinations();
        }
      } catch (e) {
        _showError('Error: $e');
      }
    }
  }

  String _formatFullDate(String isoDate) {
    try {
      final date = DateTime.parse(isoDate);
      return '${date.day}/${date.month}/${date.year}';
    } catch (_) {
      return isoDate;
    }
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 64, color: AppColors.textHint),
            const SizedBox(height: 16),
            Text(
              title,
              style: AppTextStyles.heading2.copyWith(color: AppColors.textPrimary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}