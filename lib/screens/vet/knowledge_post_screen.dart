// lib/screens/vet/knowledge_post_screen.dart
// Developed by Sir Enocks Cor Technologies
// Create and publish veterinary knowledge articles

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../constants/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../models/vet_model.dart';
import '../../services/vet_database_service.dart';
import '../../widgets/custom_text_field.dart';

class KnowledgePostScreen extends StatefulWidget {
  const KnowledgePostScreen({super.key});

  @override
  State<KnowledgePostScreen> createState() => _KnowledgePostScreenState();
}

class _KnowledgePostScreenState extends State<KnowledgePostScreen> {
  final _formKey = GlobalKey<FormState>();
  
  // Controllers
  final _titleCtrl = TextEditingController();
  final _mainContentCtrl = TextEditingController();
  final _symptomsCtrl = TextEditingController();
  final _preventionCtrl = TextEditingController();
  final _treatmentCtrl = TextEditingController();
  
  // Dropdown values
  String _postType = 'disease';
  String _animalType = 'cattle';
  String _urgencyLevel = 'normal';
  
  bool _isSubmitting = false;
  VetProfile? _myProfile;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final user = context.read<AuthProvider>().user;
      if (user == null) return;

      final profile = await VetDatabaseService.getProfileByUserId(user.userId);
      
      if (mounted) {
        setState(() {
          _myProfile = profile;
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
  void dispose() {
    _titleCtrl.dispose();
    _mainContentCtrl.dispose();
    _symptomsCtrl.dispose();
    _preventionCtrl.dispose();
    _treatmentCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      _showError('Please fill in all required fields');
      return;
    }

    if (_myProfile == null || _myProfile!.status != 'verified') {
      _showError('Only verified veterinary officers can post articles');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final user = context.read<AuthProvider>().user!;
      
      final post = VetKnowledgePost(
        authorId: user.userId,
        authorName: user.fullName,
        vetId: _myProfile!.id ?? 0,
        district: _myProfile!.district,
        wards: _myProfile!.wards,
        postType: _postType,
        category: _postType,
        animalType: _animalType,
        title: _titleCtrl.text.trim(),
        body: _mainContentCtrl.text.trim(),
        isUrgent: _urgencyLevel == 'urgent' ? 1 : 0,
        createdAt: DateTime.now().toIso8601String(),
      );

      await VetDatabaseService.savePost(post);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Article published successfully!'),
          backgroundColor: AppColors.success,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      _showError('Error publishing article: $e');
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
    if (_loading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Create Article'),
          backgroundColor: const Color(0xFF2E7D32),
          foregroundColor: Colors.white,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_myProfile == null || _myProfile!.status != 'verified') {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Create Article'),
          backgroundColor: const Color(0xFF2E7D32),
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_outline, size: 64, color: AppColors.textHint),
                const SizedBox(height: 16),
                Text(
                  'Access Restricted',
                  style: AppTextStyles.heading2,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Only verified veterinary officers can publish knowledge articles.',
                  style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Go Back'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Create Knowledge Article'),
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
                    const Icon(Icons.info_outline, color: Color(0xFF2E7D32)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Share your veterinary expertise with farmers in your area. '
                        'Your article will be visible to all farmers in ${_myProfile!.district}.',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: const Color(0xFF2E7D32),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Article Type Section
              Text('Article Type', style: AppTextStyles.heading3),
              const SizedBox(height: 16),

              // Post Type Dropdown
              DropdownButtonFormField<String>(
                value: _postType,
                decoration: InputDecoration(
                  labelText: 'Post Type *',
                  prefixIcon: const Icon(Icons.category_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                items: const [
                  DropdownMenuItem(value: 'disease', child: Text('🦠 Disease Information')),
                  DropdownMenuItem(value: 'prevention', child: Text('🛡️ Prevention Tips')),
                  DropdownMenuItem(value: 'treatment', child: Text('💊 Treatment Guide')),
                  DropdownMenuItem(value: 'general', child: Text('📄 General Article')),
                  DropdownMenuItem(value: 'nutrition', child: Text('🌾 Nutrition Advice')),
                ],
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _postType = val);
                  }
                },
              ),
              const SizedBox(height: 16),

              // Animal Type Dropdown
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

              // Urgency Level Dropdown
              DropdownButtonFormField<String>(
                value: _urgencyLevel,
                decoration: InputDecoration(
                  labelText: 'Urgency Level *',
                  prefixIcon: const Icon(Icons.priority_high_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                items: const [
                  DropdownMenuItem(value: 'normal', child: Text('📘 Normal - General Information')),
                  DropdownMenuItem(value: 'important', child: Text('📙 Important - Seasonal Alert')),
                  DropdownMenuItem(value: 'urgent', child: Text('🚨 Urgent - Disease Outbreak')),
                ],
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _urgencyLevel = val);
                  }
                },
              ),
              const SizedBox(height: 24),

              // Content Section
              Text('Article Content', style: AppTextStyles.heading3),
              const SizedBox(height: 16),

              CustomTextField(
                controller: _titleCtrl,
                label: 'Article Title *',
                hint: 'e.g., Preventing Foot and Mouth Disease in Cattle',
                prefixIcon: Icons.title_outlined,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Title is required';
                  }
                  if (val.trim().length < 10) {
                    return 'Title must be at least 10 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              CustomTextField(
                controller: _mainContentCtrl,
                label: 'Main Content *',
                hint: 'Provide detailed information about the topic...',
                prefixIcon: Icons.article_outlined,
                maxLines: 8,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Content is required';
                  }
                  if (val.trim().length < 50) {
                    return 'Content must be at least 50 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // Additional Details Section
              Text('Additional Details (Optional)', style: AppTextStyles.heading3),
              const SizedBox(height: 16),

              CustomTextField(
                controller: _symptomsCtrl,
                label: 'Symptoms to Watch For',
                hint: 'e.g., Fever, loss of appetite, blisters on hooves...',
                prefixIcon: Icons.health_and_safety_outlined,
                maxLines: 4,
              ),
              const SizedBox(height: 16),

              CustomTextField(
                controller: _preventionCtrl,
                label: 'Prevention Measures',
                hint: 'e.g., Vaccination schedule, quarantine procedures...',
                prefixIcon: Icons.shield_outlined,
                maxLines: 4,
              ),
              const SizedBox(height: 16),

              CustomTextField(
                controller: _treatmentCtrl,
                label: 'Treatment Recommendations',
                hint: 'e.g., Antibiotics, supportive care, isolation...',
                prefixIcon: Icons.medical_services_outlined,
                maxLines: 4,
              ),
              const SizedBox(height: 32),

              // Preview Section
              Container(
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
                        const Icon(Icons.preview, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Text('Preview', style: AppTextStyles.heading4),
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: const Color(0xFF2E7D32).withOpacity(0.1),
                          child: const Icon(Icons.person, color: Color(0xFF2E7D32)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Dr. ${_myProfile!.fullName}',
                                style: AppTextStyles.body.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                _myProfile!.specializationEnum.label,
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _titleCtrl.text.isEmpty ? 'Your title will appear here' : _titleCtrl.text,
                      style: AppTextStyles.heading4.copyWith(
                        color: _titleCtrl.text.isEmpty ? AppColors.textHint : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _mainContentCtrl.text.isEmpty
                          ? 'Your article content will appear here...'
                          : _mainContentCtrl.text,
                      style: AppTextStyles.body.copyWith(
                        color: _mainContentCtrl.text.isEmpty ? AppColors.textHint : AppColors.textPrimary,
                      ),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // Submit Button
              ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _submit,
                icon: const Icon(Icons.publish_outlined),
                label: _isSubmitting
                    ? const Text('Publishing...')
                    : const Text('Publish Article'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E7D32),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  minimumSize: const Size(double.infinity, 50),
                ),
              ),
              const SizedBox(height: 16),

              // Info text
              Text(
                'By publishing, you confirm that the information provided is accurate '
                'and based on professional veterinary knowledge.',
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