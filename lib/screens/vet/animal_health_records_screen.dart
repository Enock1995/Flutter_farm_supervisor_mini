// lib/screens/vet/animal_health_records_screen.dart
// Developed by Sir Enocks Cor Technologies
// Track individual animal health records and treatment history

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../constants/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../models/vet_model.dart';
import '../../services/vet_database_service.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/primary_button.dart';

class AnimalHealthRecordsScreen extends StatefulWidget {
  const AnimalHealthRecordsScreen({super.key});

  @override
  State<AnimalHealthRecordsScreen> createState() => _AnimalHealthRecordsScreenState();
}

class _AnimalHealthRecordsScreenState extends State<AnimalHealthRecordsScreen> {
  List<AnimalHealthRecord> _allAnimals = [];
  List<AnimalHealthRecord> _filteredAnimals = [];
  String _filterAnimalType = 'all';
  String _filterStatus = 'all';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAnimals();
  }

  Future<void> _loadAnimals() async {
    setState(() => _loading = true);

    try {
      final user = context.read<AuthProvider>().user;
      if (user == null) return;

      final animals = await VetDatabaseService.getAnimalsByFarmer(user.userId);

      if (mounted) {
        setState(() {
          _allAnimals = animals;
          _applyFilters();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _applyFilters() {
    _filteredAnimals = _allAnimals.where((animal) {
      final typeMatch = _filterAnimalType == 'all' || animal.animalType == _filterAnimalType;
      final statusMatch = _filterStatus == 'all' || animal.healthStatus == _filterStatus;
      return typeMatch && statusMatch;
    }).toList();

    // Sort by last updated (most recent first)
    _filteredAnimals.sort((a, b) => DateTime.parse(b.lastUpdated).compareTo(DateTime.parse(a.lastUpdated)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Animal Health Records'),
        backgroundColor: const Color(0xFF1976D2),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAnimals,
          ),
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _showFilterDialog,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Statistics Summary
                _buildStatsSummary(),

                // Filter chips
                if (_filterAnimalType != 'all' || _filterStatus != 'all')
                  _buildActiveFilters(),

                // Animals list
                Expanded(
                  child: _filteredAnimals.isEmpty
                      ? _EmptyState(
                          icon: Icons.pets_outlined,
                          title: 'No Animals Found',
                          message: _allAnimals.isEmpty
                              ? 'Add your first animal to start tracking health records.'
                              : 'No animals match the selected filters.',
                        )
                      : RefreshIndicator(
                          onRefresh: _loadAnimals,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _filteredAnimals.length,
                            itemBuilder: (context, index) {
                              return _buildAnimalCard(_filteredAnimals[index]);
                            },
                          ),
                        ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddAnimalDialog,
        icon: const Icon(Icons.add),
        label: const Text('Add Animal'),
        backgroundColor: const Color(0xFF1976D2),
      ),
    );
  }

  Widget _buildStatsSummary() {
    final totalAnimals = _allAnimals.length;
    final healthyCount = _allAnimals.where((a) => a.healthStatus == 'healthy').length;
    final sickCount = _allAnimals.where((a) => a.healthStatus == 'sick').length;
    final underTreatmentCount = _allAnimals.where((a) => a.healthStatus == 'under_treatment').length;

    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            child: _buildStatCard(
              icon: Icons.pets,
              count: totalAnimals,
              label: 'Total',
              color: const Color(0xFF1976D2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildStatCard(
              icon: Icons.check_circle,
              count: healthyCount,
              label: 'Healthy',
              color: AppColors.success,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildStatCard(
              icon: Icons.medical_services,
              count: underTreatmentCount,
              label: 'Treatment',
              color: AppColors.warning,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildStatCard(
              icon: Icons.warning,
              count: sickCount,
              label: 'Sick',
              color: AppColors.error,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required int count,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 4),
          Text(
            count.toString(),
            style: AppTextStyles.heading3.copyWith(color: color),
          ),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveFilters() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.white,
      child: Row(
        children: [
          const Text('Filters: ', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(width: 8),
          if (_filterAnimalType != 'all')
            Chip(
              label: Text(AnimalType.fromValue(_filterAnimalType).label),
              deleteIcon: const Icon(Icons.close, size: 16),
              onDeleted: () {
                setState(() {
                  _filterAnimalType = 'all';
                  _applyFilters();
                });
              },
            ),
          if (_filterStatus != 'all') ...[
            const SizedBox(width: 8),
            Chip(
              label: Text(_filterStatus.replaceAll('_', ' ').toUpperCase()),
              deleteIcon: const Icon(Icons.close, size: 16),
              onDeleted: () {
                setState(() {
                  _filterStatus = 'all';
                  _applyFilters();
                });
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAnimalCard(AnimalHealthRecord animal) {
    final statusColor = _getHealthStatusColor(animal.healthStatus);
    final age = _calculateAge(animal.dateOfBirth);

    return GestureDetector(
      onTap: () => _showAnimalDetails(animal),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.divider),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1976D2).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    AnimalType.fromValue(animal.animalType).emoji,
                    style: const TextStyle(fontSize: 32),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        animal.animalId,
                        style: AppTextStyles.body.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        '${AnimalType.fromValue(animal.animalType).label} • ${animal.breed}',
                        style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
                      ),
                      Text(
                        'Age: $age • ${animal.gender == 'male' ? '♂ Male' : '♀ Female'}',
                        style: AppTextStyles.caption.copyWith(color: AppColors.textHint),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: statusColor.withOpacity(0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _getHealthStatusIcon(animal.healthStatus),
                        size: 16,
                        color: statusColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        animal.healthStatus.replaceAll('_', ' ').toUpperCase(),
                        style: AppTextStyles.caption.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Quick Info
            Row(
              children: [
                _buildInfoChip(Icons.scale, '${animal.weight} kg'),
                const SizedBox(width: 8),
                _buildInfoChip(Icons.location_on, animal.location),
                const Spacer(),
                Text(
                  'Updated ${_formatDate(animal.lastUpdated)}',
                  style: AppTextStyles.caption.copyWith(color: AppColors.textHint),
                ),
              ],
            ),

            // Current Condition (if not healthy)
            if (animal.currentCondition.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.warning.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.warning.withOpacity(0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 16, color: AppColors.warning),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        animal.currentCondition,
                        style: AppTextStyles.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Color _getHealthStatusColor(String status) {
    switch (status) {
      case 'healthy':
        return AppColors.success;
      case 'sick':
        return AppColors.error;
      case 'under_treatment':
        return AppColors.warning;
      case 'recovered':
        return AppColors.info;
      default:
        return AppColors.textHint;
    }
  }

  IconData _getHealthStatusIcon(String status) {
    switch (status) {
      case 'healthy':
        return Icons.check_circle;
      case 'sick':
        return Icons.warning;
      case 'under_treatment':
        return Icons.medical_services;
      case 'recovered':
        return Icons.health_and_safety;
      default:
        return Icons.help_outline;
    }
  }

  String _calculateAge(String dateOfBirth) {
    try {
      final dob = DateTime.parse(dateOfBirth);
      final now = DateTime.now();
      final diff = now.difference(dob);
      
      if (diff.inDays < 30) return '${diff.inDays} days';
      if (diff.inDays < 365) return '${(diff.inDays / 30).floor()} months';
      
      final years = (diff.inDays / 365).floor();
      final months = ((diff.inDays % 365) / 30).floor();
      
      if (months > 0) return '$years yr $months mo';
      return '$years year${years > 1 ? 's' : ''}';
    } catch (_) {
      return 'Unknown';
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

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Filter Animals'),
        content: StatefulBuilder(
          builder: (context, setDialogState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Animal Type', style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      label: const Text('All'),
                      selected: _filterAnimalType == 'all',
                      onSelected: (selected) {
                        setDialogState(() => _filterAnimalType = 'all');
                      },
                    ),
                    ...AnimalType.values.map((type) => FilterChip(
                          label: Text(type.label),
                          selected: _filterAnimalType == type.value,
                          onSelected: (selected) {
                            setDialogState(() => _filterAnimalType = type.value);
                          },
                        )),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Health Status', style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      label: const Text('All'),
                      selected: _filterStatus == 'all',
                      onSelected: (selected) {
                        setDialogState(() => _filterStatus = 'all');
                      },
                    ),
                    FilterChip(
                      label: const Text('Healthy'),
                      selected: _filterStatus == 'healthy',
                      onSelected: (selected) {
                        setDialogState(() => _filterStatus = 'healthy');
                      },
                    ),
                    FilterChip(
                      label: const Text('Sick'),
                      selected: _filterStatus == 'sick',
                      onSelected: (selected) {
                        setDialogState(() => _filterStatus = 'sick');
                      },
                    ),
                    FilterChip(
                      label: const Text('Under Treatment'),
                      selected: _filterStatus == 'under_treatment',
                      onSelected: (selected) {
                        setDialogState(() => _filterStatus = 'under_treatment');
                      },
                    ),
                  ],
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() => _applyFilters());
              Navigator.pop(context);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddAnimalDialog() async {
    final formKey = GlobalKey<FormState>();
    final animalIdCtrl = TextEditingController();
    final breedCtrl = TextEditingController();
    final weightCtrl = TextEditingController();
    final locationCtrl = TextEditingController();
    final conditionCtrl = TextEditingController();

    String animalType = 'cattle';
    String gender = 'male';
    String healthStatus = 'healthy';
    DateTime dateOfBirth = DateTime.now().subtract(const Duration(days: 365));

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add New Animal'),
        content: SingleChildScrollView(
          child: StatefulBuilder(
            builder: (context, setDialogState) {
              return Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Animal Type
                    DropdownButtonFormField<String>(
                      value: animalType,
                      decoration: const InputDecoration(
                        labelText: 'Animal Type *',
                        prefixIcon: Icon(Icons.pets),
                      ),
                      items: AnimalType.values.map((type) {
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
                          setDialogState(() => animalType = val);
                        }
                      },
                    ),
                    const SizedBox(height: 16),

                    // Animal ID
                    CustomTextField(
                      controller: animalIdCtrl,
                      label: 'Animal ID/Tag Number *',
                      hint: 'e.g., TAG-001, Ear Tag #123',
                      prefixIcon: Icons.tag,
                      validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),

                    // Breed
                    CustomTextField(
                      controller: breedCtrl,
                      label: 'Breed *',
                      hint: 'e.g., Brahman, Nguni, Mashona',
                      prefixIcon: Icons.category,
                      validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),

                    // Gender
                    DropdownButtonFormField<String>(
                      value: gender,
                      decoration: const InputDecoration(
                        labelText: 'Gender *',
                        prefixIcon: Icon(Icons.wc),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'male', child: Text('♂ Male')),
                        DropdownMenuItem(value: 'female', child: Text('♀ Female')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => gender = val);
                        }
                      },
                    ),
                    const SizedBox(height: 16),

                    // Date of Birth
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.cake),
                      title: const Text('Date of Birth'),
                      subtitle: Text('${dateOfBirth.day}/${dateOfBirth.month}/${dateOfBirth.year}'),
                      trailing: const Icon(Icons.edit),
                      onTap: () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: dateOfBirth,
                          firstDate: DateTime.now().subtract(const Duration(days: 365 * 20)),
                          lastDate: DateTime.now(),
                        );
                        if (date != null) {
                          setDialogState(() => dateOfBirth = date);
                        }
                      },
                    ),
                    const SizedBox(height: 16),

                    // Weight
                    CustomTextField(
                      controller: weightCtrl,
                      label: 'Weight (kg) *',
                      hint: 'e.g., 350',
                      prefixIcon: Icons.scale,
                      keyboardType: TextInputType.number,
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'Required';
                        if (double.tryParse(val.trim()) == null) return 'Invalid number';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Location
                    CustomTextField(
                      controller: locationCtrl,
                      label: 'Location/Pen *',
                      hint: 'e.g., Pen A, Paddock 3',
                      prefixIcon: Icons.location_on,
                      validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),

                    // Health Status
                    DropdownButtonFormField<String>(
                      value: healthStatus,
                      decoration: const InputDecoration(
                        labelText: 'Health Status *',
                        prefixIcon: Icon(Icons.health_and_safety),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'healthy', child: Text('✓ Healthy')),
                        DropdownMenuItem(value: 'sick', child: Text('⚠ Sick')),
                        DropdownMenuItem(value: 'under_treatment', child: Text('💊 Under Treatment')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => healthStatus = val);
                        }
                      },
                    ),
                    const SizedBox(height: 16),

                    // Current Condition
                    if (healthStatus != 'healthy')
                      CustomTextField(
                        controller: conditionCtrl,
                        label: 'Current Condition/Symptoms',
                        hint: 'Describe current health issues...',
                        prefixIcon: Icons.description,
                        maxLines: 3,
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (formKey.currentState!.validate()) {
                Navigator.pop(context, true);

                try {
                  final user = context.read<AuthProvider>().user!;

                  final animal = AnimalHealthRecord(
                    farmerId: user.userId,
                    animalType: animalType,
                    animalId: animalIdCtrl.text.trim(),
                    breed: breedCtrl.text.trim(),
                    gender: gender,
                    dateOfBirth: dateOfBirth.toIso8601String(),
                    weight: double.tryParse(weightCtrl.text.trim()) ?? 0,
                    location: locationCtrl.text.trim(),
                    healthStatus: healthStatus,
                    currentCondition: conditionCtrl.text.trim(),
                    lastUpdated: DateTime.now().toIso8601String(),
                  );

                  await VetDatabaseService.createAnimalRecord(animal);

                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('✅ Animal record created!'),
                        backgroundColor: AppColors.success,
                      ),
                    );
                    _loadAnimals();
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Error: $e'),
                        backgroundColor: AppColors.error,
                      ),
                    );
                  }
                }
              }
            },
            child: const Text('Add Animal'),
          ),
        ],
      ),
    );
  }

  void _showAnimalDetails(AnimalHealthRecord animal) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AnimalDetailScreen(animal: animal, onUpdate: _loadAnimals),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// ANIMAL DETAIL SCREEN
// ══════════════════════════════════════════════════════════════════════════════

class AnimalDetailScreen extends StatefulWidget {
  final AnimalHealthRecord animal;
  final VoidCallback onUpdate;

  const AnimalDetailScreen({
    super.key,
    required this.animal,
    required this.onUpdate,
  });

  @override
  State<AnimalDetailScreen> createState() => _AnimalDetailScreenState();
}

class _AnimalDetailScreenState extends State<AnimalDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<TreatmentRecord> _treatments = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadTreatments();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadTreatments() async {
    setState(() => _loading = true);

    try {
      final treatments = await VetDatabaseService.getTreatmentsByAnimal(widget.animal.id!);

      if (mounted) {
        setState(() {
          _treatments = treatments;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final age = _calculateAge(widget.animal.dateOfBirth);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.animal.animalId),
        backgroundColor: const Color(0xFF1976D2),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () => _editAnimal(),
          ),
          PopupMenuButton<String>(
            onSelected: (action) {
              if (action == 'delete') {
                _deleteAnimal();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete, color: AppColors.error),
                    SizedBox(width: 8),
                    Text('Delete Animal'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Animal Profile Header
          Container(
            padding: const EdgeInsets.all(20),
            color: Colors.white,
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1976D2).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        AnimalType.fromValue(widget.animal.animalType).emoji,
                        style: const TextStyle(fontSize: 48),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.animal.animalId,
                            style: AppTextStyles.heading2,
                          ),
                          Text(
                            '${widget.animal.breed} • $age',
                            style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
                          ),
                          Text(
                            '${widget.animal.gender == 'male' ? '♂ Male' : '♀ Female'} • ${widget.animal.weight} kg',
                            style: AppTextStyles.caption.copyWith(color: AppColors.textHint),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: _getHealthStatusColor(widget.animal.healthStatus).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _getHealthStatusColor(widget.animal.healthStatus).withOpacity(0.3),
                        ),
                      ),
                      child: Text(
                        widget.animal.healthStatus.replaceAll('_', ' ').toUpperCase(),
                        style: AppTextStyles.caption.copyWith(
                          color: _getHealthStatusColor(widget.animal.healthStatus),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (widget.animal.currentCondition.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.warning.withOpacity(0.2)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, color: AppColors.warning),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            widget.animal.currentCondition,
                            style: AppTextStyles.body,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Tabs
          TabBar(
            controller: _tabController,
            labelColor: const Color(0xFF1976D2),
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: const Color(0xFF1976D2),
            tabs: const [
              Tab(text: 'Details'),
              Tab(text: 'Treatments'),
              Tab(text: 'History'),
            ],
          ),

          // Tab Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildDetailsTab(),
                _buildTreatmentsTab(),
                _buildHistoryTab(),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: _tabController.index == 1
          ? FloatingActionButton.extended(
              onPressed: _addTreatment,
              icon: const Icon(Icons.add),
              label: const Text('Add Treatment'),
              backgroundColor: const Color(0xFF1976D2),
            )
          : null,
    );
  }

  Widget _buildDetailsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _DetailCard(
          title: 'Basic Information',
          children: [
            _DetailRow(label: 'Animal ID', value: widget.animal.animalId),
            _DetailRow(label: 'Type', value: AnimalType.fromValue(widget.animal.animalType).label),
            _DetailRow(label: 'Breed', value: widget.animal.breed),
            _DetailRow(label: 'Gender', value: widget.animal.gender == 'male' ? 'Male' : 'Female'),
            _DetailRow(label: 'Date of Birth', value: _formatFullDate(widget.animal.dateOfBirth)),
            _DetailRow(label: 'Age', value: _calculateAge(widget.animal.dateOfBirth)),
          ],
        ),
        const SizedBox(height: 16),
        _DetailCard(
          title: 'Physical Details',
          children: [
            _DetailRow(label: 'Weight', value: '${widget.animal.weight} kg'),
            _DetailRow(label: 'Location', value: widget.animal.location),
          ],
        ),
        const SizedBox(height: 16),
        _DetailCard(
          title: 'Health Status',
          children: [
            _DetailRow(
              label: 'Status',
              value: widget.animal.healthStatus.replaceAll('_', ' ').toUpperCase(),
            ),
            if (widget.animal.currentCondition.isNotEmpty)
              _DetailRow(label: 'Current Condition', value: widget.animal.currentCondition),
            _DetailRow(label: 'Last Updated', value: _formatFullDate(widget.animal.lastUpdated)),
          ],
        ),
      ],
    );
  }

  Widget _buildTreatmentsTab() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_treatments.isEmpty) {
      return _EmptyState(
        icon: Icons.medical_services_outlined,
        title: 'No Treatments',
        message: 'Treatment records will appear here.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _treatments.length,
      itemBuilder: (context, index) {
        final treatment = _treatments[index];
        return _TreatmentCard(treatment: treatment);
      },
    );
  }

  Widget _buildHistoryTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Coming soon: Full health history timeline', 
          style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Color _getHealthStatusColor(String status) {
    switch (status) {
      case 'healthy':
        return AppColors.success;
      case 'sick':
        return AppColors.error;
      case 'under_treatment':
        return AppColors.warning;
      case 'recovered':
        return AppColors.info;
      default:
        return AppColors.textHint;
    }
  }

  String _calculateAge(String dateOfBirth) {
    try {
      final dob = DateTime.parse(dateOfBirth);
      final now = DateTime.now();
      final diff = now.difference(dob);
      
      if (diff.inDays < 30) return '${diff.inDays} days';
      if (diff.inDays < 365) return '${(diff.inDays / 30).floor()} months';
      
      final years = (diff.inDays / 365).floor();
      final months = ((diff.inDays % 365) / 30).floor();
      
      if (months > 0) return '$years yr $months mo';
      return '$years year${years > 1 ? 's' : ''}';
    } catch (_) {
      return 'Unknown';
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

  void _editAnimal() {
    // TODO: Implement edit functionality
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Edit functionality coming soon!')),
    );
  }

  Future<void> _deleteAnimal() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Animal'),
        content: const Text('Are you sure you want to delete this animal record? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await VetDatabaseService.deleteAnimalRecord(widget.animal.id!);
        
        if (mounted) {
          widget.onUpdate();
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Animal record deleted'),
              backgroundColor: AppColors.warning,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: $e'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }

  void _addTreatment() {
    // TODO: Implement add treatment
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Add treatment functionality coming soon!')),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// HELPER WIDGETS
// ══════════════════════════════════════════════════════════════════════════════

class _DetailCard extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _DetailCard({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.heading4),
          const Divider(height: 24),
          ...children,
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _TreatmentCard extends StatelessWidget {
  final TreatmentRecord treatment;

  const _TreatmentCard({required this.treatment});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.medical_services, color: Color(0xFF2E7D32)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  treatment.treatmentType,
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                _formatDate(treatment.dateAdministered),
                style: AppTextStyles.caption.copyWith(color: AppColors.textHint),
              ),
            ],
          ),
          if (treatment.medication.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Medication: ${treatment.medication}', style: AppTextStyles.bodySmall),
          ],
          if (treatment.dosage.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Dosage: ${treatment.dosage}', style: AppTextStyles.bodySmall),
          ],
          if (treatment.notes.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Notes: ${treatment.notes}', 
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
          ],
          if (treatment.administeredBy.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('By: Dr. ${treatment.administeredBy}',
              style: AppTextStyles.caption.copyWith(color: const Color(0xFF2E7D32))),
          ],
        ],
      ),
    );
  }

  String _formatDate(String isoDate) {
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
