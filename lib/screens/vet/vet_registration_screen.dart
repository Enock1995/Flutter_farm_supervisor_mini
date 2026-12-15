// lib/screens/vet/vet_registration_screen.dart
// Developed by Sir Enocks Cor Technologies
// Veterinary Officer Registration Screen

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../constants/app_theme.dart';
import '../../constants/zimbabwe_districts.dart';
import '../../providers/auth_provider.dart';
import '../../models/vet_model.dart';
import '../../services/vet_database_service.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/primary_button.dart';

class VetRegistrationScreen extends StatefulWidget {
  const VetRegistrationScreen({super.key});

  @override
  State<VetRegistrationScreen> createState() => _VetRegistrationScreenState();
}

class _VetRegistrationScreenState extends State<VetRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  
  // Controllers
  final _regNumberCtrl = TextEditingController();
  final _qualificationCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _customWardCtrl = TextEditingController();
  final _customDistrictCtrl = TextEditingController();
  
  // Dropdowns
  String _specialization = 'general';
  String _selectedProvince = 'Harare';
  String? _selectedDistrict;
  List<String> _selectedWards = [];
  bool _isCustomDistrict = false;
  
  bool _isSubmitting = false;

  static const _specializations = [
    ('general', 'General Veterinary'),
    ('poultry', 'Poultry Specialist'),
    ('dairy', 'Dairy Cattle Specialist'),
    ('beef', 'Beef Cattle Specialist'),
    ('smallAnimals', 'Small Animals'),
  ];

  // Predefined wards 1-10
  final _predefinedWards = [
    'Ward 1', 'Ward 2', 'Ward 3', 'Ward 4', 'Ward 5',
    'Ward 6', 'Ward 7', 'Ward 8', 'Ward 9', 'Ward 10',
  ];

  List<String> _getProvinces() {
    return ZimbabweDistricts.provinceDistricts.keys.toList()..sort();
  }

  List<String> _getDistrictsForProvince(String province) {
    return ZimbabweDistricts.provinceDistricts[province] ?? [];
  }

  @override
  void initState() {
    super.initState();
    // Initialize with districts for default province
    final districts = _getDistrictsForProvince(_selectedProvince);
    if (districts.isNotEmpty) {
      _selectedDistrict = districts.first;
    }
  }

  @override
  void dispose() {
    _regNumberCtrl.dispose();
    _qualificationCtrl.dispose();
    _emailCtrl.dispose();
    _customWardCtrl.dispose();
    _customDistrictCtrl.dispose();
    super.dispose();
  }

  void _addCustomWard() {
    final wardText = _customWardCtrl.text.trim();
    if (wardText.isEmpty) {
      _showError('Please enter a ward name');
      return;
    }

    if (_selectedWards.contains(wardText)) {
      _showError('Ward already added');
      return;
    }

    setState(() {
      _selectedWards.add(wardText);
      _customWardCtrl.clear();
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      _showError('Please fill in all required fields');
      return;
    }

    if (_selectedWards.isEmpty) {
      _showError('Please select at least one ward you will serve');
      return;
    }

    // Determine final district
    String finalDistrict;
    if (_isCustomDistrict) {
      finalDistrict = _customDistrictCtrl.text.trim();
      if (finalDistrict.isEmpty) {
        _showError('Please enter your district name');
        return;
      }
    } else {
      if (_selectedDistrict == null) {
        _showError('Please select a district');
        return;
      }
      finalDistrict = _selectedDistrict!;
    }

    setState(() => _isSubmitting = true);

    try {
      final user = context.read<AuthProvider>().user;
      if (user == null) {
        throw Exception('User not logged in');
      }

      // Create vet profile
      final profile = VetProfile(
        userId: user.userId,
        fullName: user.fullName,
        registrationNumber: _regNumberCtrl.text.trim(),
        specialization: _specialization,
        qualification: _qualificationCtrl.text.trim(),
        yearsExperience: 0, // Not collected anymore
        district: finalDistrict,
        wards: _selectedWards.join(', '),
        province: _selectedProvince,
        phone: user.phone,
        email: _emailCtrl.text.trim(),
        idPhotoPath: '', // Not required anymore
        certificatePhotoPath: '', // Not required anymore
        status: 'pending',
        createdAt: DateTime.now().toIso8601String(),
      );

      // Save to database
      await VetDatabaseService.saveProfile(profile);

      if (!mounted) return;

      // Show success
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Application submitted successfully! '
              'You will be notified once approved by admin.'),
          backgroundColor: AppColors.success,
          duration: Duration(seconds: 5),
        ),
      );

      // Go back
      Navigator.pop(context);
    } catch (e) {
      _showError('Error submitting application: $e');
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
    final availableProvinces = _getProvinces();
    final availableDistricts = _getDistrictsForProvince(_selectedProvince);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Veterinary Officer Registration'),
        backgroundColor: const Color(0xFF2E7D32),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Info banner
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF2E7D32).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF2E7D32).withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.medical_services, color: Color(0xFF2E7D32)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Register as a Veterinary Officer to connect with farmers '
                        'in your service area. Your application will be reviewed by admin.',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: const Color(0xFF2E7D32),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Professional Details Section
              Text('Professional Details', style: AppTextStyles.heading3),
              const SizedBox(height: 16),

              CustomTextField(
                controller: _regNumberCtrl,
                label: 'Zimbabwe Vet Council Registration Number *',
                hint: 'e.g., ZVC12345',
                prefixIcon: Icons.badge_outlined,
                validator: (val) {
                  if (val == null || val.isEmpty) {
                    return 'Registration number is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              CustomTextField(
                controller: _qualificationCtrl,
                label: 'Qualification *',
                hint: 'e.g., DVM, BVSc, Vet Tech',
                prefixIcon: Icons.school_outlined,
                validator: (val) {
                  if (val == null || val.isEmpty) {
                    return 'Qualification is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Specialization dropdown
              DropdownButtonFormField<String>(
                value: _specialization,
                decoration: InputDecoration(
                  labelText: 'Specialization *',
                  prefixIcon: const Icon(Icons.category_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                items: _specializations.map((s) {
                  return DropdownMenuItem(
                    value: s.$1,
                    child: Text(s.$2),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _specialization = val);
                  }
                },
              ),
              const SizedBox(height: 24),

              // Service Area Section
              Text('Service Area', style: AppTextStyles.heading3),
              const SizedBox(height: 16),

              // Province dropdown
              DropdownButtonFormField<String>(
                value: _selectedProvince,
                decoration: InputDecoration(
                  labelText: 'Province *',
                  prefixIcon: const Icon(Icons.location_city_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                items: availableProvinces.map((p) {
                  return DropdownMenuItem(
                    value: p,
                    child: Text(p),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _selectedProvince = val;
                      // Update districts based on province
                      final newDistricts = _getDistrictsForProvince(val);
                      if (newDistricts.isNotEmpty) {
                        _selectedDistrict = newDistricts.first;
                      } else {
                        _selectedDistrict = null;
                      }
                      _isCustomDistrict = false;
                      _customDistrictCtrl.clear();
                    });
                  }
                },
              ),
              const SizedBox(height: 16),

              // District dropdown OR custom input
              if (!_isCustomDistrict && availableDistricts.isNotEmpty)
                DropdownButtonFormField<String>(
                  value: _selectedDistrict,
                  decoration: InputDecoration(
                    labelText: 'District *',
                    prefixIcon: const Icon(Icons.map_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      tooltip: 'Enter custom district',
                      onPressed: () {
                        setState(() {
                          _isCustomDistrict = true;
                        });
                      },
                    ),
                  ),
                  items: availableDistricts.map((d) {
                    return DropdownMenuItem(
                      value: d,
                      child: Text(d),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _selectedDistrict = val);
                    }
                  },
                )
              else
                CustomTextField(
                  controller: _customDistrictCtrl,
                  label: 'District (Custom) *',
                  hint: 'Enter your district name',
                  prefixIcon: Icons.map_outlined,
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.list_outlined, size: 20),
                    tooltip: 'Select from list',
                    onPressed: availableDistricts.isEmpty
                        ? null
                        : () {
                            setState(() {
                              _isCustomDistrict = false;
                              if (availableDistricts.isNotEmpty) {
                                _selectedDistrict = availableDistricts.first;
                              }
                            });
                          },
                  ),
                  validator: (val) {
                    if (_isCustomDistrict && (val == null || val.isEmpty)) {
                      return 'District is required';
                    }
                    return null;
                  },
                ),
              const SizedBox(height: 16),

              // Wards multi-select (predefined wards 1-10)
              Text('Wards You Will Serve *', style: AppTextStyles.body),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _predefinedWards.map((ward) {
                  final isSelected = _selectedWards.contains(ward);
                  return FilterChip(
                    label: Text(ward),
                    selected: isSelected,
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selectedWards.add(ward);
                        } else {
                          _selectedWards.remove(ward);
                        }
                      });
                    },
                    selectedColor: const Color(0xFF2E7D32).withOpacity(0.2),
                    checkmarkColor: const Color(0xFF2E7D32),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // Custom ward input
              Text('Add Custom Ward (e.g., Ward 36 Mberengwa)', 
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: CustomTextField(
                      controller: _customWardCtrl,
                      label: 'Custom Ward',
                      hint: 'e.g., Ward 36 Mberengwa',
                      prefixIcon: Icons.add_location_outlined,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _addCustomWard,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E7D32),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Selected wards display
              if (_selectedWards.isNotEmpty) ...[
                Text('Selected Wards:', style: AppTextStyles.bodySmall.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                )),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _selectedWards.map((ward) {
                    return Chip(
                      label: Text(ward),
                      deleteIcon: const Icon(Icons.close, size: 18),
                      onDeleted: () {
                        setState(() => _selectedWards.remove(ward));
                      },
                      backgroundColor: const Color(0xFF2E7D32).withOpacity(0.1),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
              ],

              const SizedBox(height: 8),

              // Contact Section
              Text('Contact Information', style: AppTextStyles.heading3),
              const SizedBox(height: 16),

              CustomTextField(
                controller: _emailCtrl,
                label: 'Email Address (Optional)',
                hint: 'your.email@example.com',
                prefixIcon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 32),

              // Submit Button
              PrimaryButton(
                label: 'Submit Application',
                icon: Icons.send_outlined,
                isLoading: _isSubmitting,
                onPressed: _submit,
              ),
              const SizedBox(height: 16),

              // Info text
              Text(
                'Your application will be reviewed by the admin. '
                'You will receive a notification once approved.',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}