import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons/heroicons.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../providers/auth_provider.dart';
import '../services/database_service.dart';

class KycBusinessDetailsScreen extends StatefulWidget {
  const KycBusinessDetailsScreen({super.key});

  @override
  State<KycBusinessDetailsScreen> createState() => _KycBusinessDetailsScreenState();
}

class _KycBusinessDetailsScreenState extends State<KycBusinessDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _businessNameController = TextEditingController();
  final _yearEstablishedController = TextEditingController();
  final _locationController = TextEditingController();
  final _emailController = TextEditingController();
  final _websiteController = TextEditingController();
  final _descriptionController = TextEditingController();
  
  String? _selectedBusinessType;
  File? _logoImage;
  File? _bannerImage;
  bool _isLoading = false;

  final List<String> _businessTypes = [
    'individual',
    'small_business', 
    'enterprise',
  ];

  final Map<String, String> _businessTypeLabels = {
    'individual': 'Individual/Freelancer',
    'small_business': 'Small Business (1-50 employees)',
    'enterprise': 'Enterprise (50+ employees)',
  };

  @override
  void dispose() {
    _businessNameController.dispose();
    _yearEstablishedController.dispose();
    _locationController.dispose();
    _emailController.dispose();
    _websiteController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(bool isLogo) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: isLogo ? 512 : 1024,
      maxHeight: isLogo ? 512 : 512,
      imageQuality: 85,
    );

    if (pickedFile != null) {
      setState(() {
        if (isLogo) {
          _logoImage = File(pickedFile.path);
        } else {
          _bannerImage = File(pickedFile.path);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('Business Details'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const HeroIcon(HeroIcons.arrowLeft, style: HeroIconStyle.outline),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Progress indicator
            Container(
              margin: const EdgeInsets.all(24),
              width: double.infinity,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: 0.75, // 3/4 progress
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.secondary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
            
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      const Text(
                        'Tell us about your business',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      
                      const SizedBox(height: 12),
                      
                      const Text(
                        'This information helps us create your professional business profile and connect you with relevant B2B opportunities. CAC verification is required before you can use B2B features.',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                          height: 1.5,
                        ),
                      ),
                      
                      const SizedBox(height: 32),
                      
                      // Business Name
                      _buildSectionTitle('Business Name'),
                      TextFormField(
                        controller: _businessNameController,
                        decoration: _inputDecoration(
                          'Enter your business name',
                          HeroIcons.buildingOffice,
                        ),
                        validator: (value) {
                          if (value?.isEmpty ?? true) {
                            return 'Business name is required';
                          }
                          return null;
                        },
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Business Type
                      _buildSectionTitle('Business Type'),
                      DropdownButtonFormField<String>(
                        value: _selectedBusinessType,
                        decoration: _inputDecoration(
                          'Select your business type',
                          HeroIcons.buildingStorefront,
                        ),
                        items: _businessTypes.map((type) => DropdownMenuItem(
                          value: type,
                          child: Text(_businessTypeLabels[type] ?? type),
                        )).toList(),
                        onChanged: (value) => setState(() => _selectedBusinessType = value),
                        validator: (value) => value == null ? 'Please select your business type' : null,
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Year Established
                      _buildSectionTitle('Year Established'),
                      TextFormField(
                        controller: _yearEstablishedController,
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration(
                          'e.g., 2020',
                          HeroIcons.calendar,
                        ),
                        validator: (value) {
                          if (value?.isEmpty ?? true) {
                            return 'Year established is required';
                          }
                          final year = int.tryParse(value!);
                          if (year == null || year < 1900 || year > DateTime.now().year) {
                            return 'Please enter a valid year';
                          }
                          return null;
                        },
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Location
                      _buildSectionTitle('Business Location'),
                      TextFormField(
                        controller: _locationController,
                        decoration: _inputDecoration(
                          'Enter your business location',
                          HeroIcons.mapPin,
                        ),
                        validator: (value) {
                          if (value?.isEmpty ?? true) {
                            return 'Business location is required';
                          }
                          return null;
                        },
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Business Email
                      _buildSectionTitle('Business Email'),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: _inputDecoration(
                          'Enter your business email',
                          HeroIcons.envelope,
                        ),
                        validator: (value) {
                          if (value?.isEmpty ?? true) {
                            return 'Business email is required';
                          }
                          if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value!)) {
                            return 'Please enter a valid email address';
                          }
                          return null;
                        },
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Website (Optional)
                      _buildSectionTitle('Website (Optional)'),
                      TextFormField(
                        controller: _websiteController,
                        keyboardType: TextInputType.url,
                        decoration: _inputDecoration(
                          'https://yourwebsite.com',
                          HeroIcons.globeAlt,
                        ),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Business Description
                      _buildSectionTitle('Business Description'),
                      TextFormField(
                        controller: _descriptionController,
                        maxLines: 4,
                        decoration: _inputDecoration(
                          'Describe what your business does, services offered, etc.',
                          HeroIcons.documentText,
                        ),
                        validator: (value) {
                          if (value?.isEmpty ?? true) {
                            return 'Business description is required';
                          }
                          if (value!.length < 20) {
                            return 'Please provide a more detailed description (at least 20 characters)';
                          }
                          return null;
                        },
                      ),
                      
                      const SizedBox(height: 32),
                      
                      // Logo Upload
                      _buildSectionTitle('Business Logo (Optional)'),
                      const Text(
                        'Upload your business logo for professional branding',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildImageUpload(
                        isLogo: true,
                        image: _logoImage,
                        onTap: () => _pickImage(true),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Banner Upload
                      _buildSectionTitle('Business Banner (Optional)'),
                      const Text(
                        'Upload a banner image to showcase your business',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildImageUpload(
                        isLogo: false,
                        image: _bannerImage,
                        onTap: () => _pickImage(false),
                      ),
                      
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ),
            
            // Continue button
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              child: ElevatedButton(
                onPressed: _isLoading ? null : _handleContinue,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Complete Business Setup',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: Colors.black87,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint, HeroIcons icon) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.grey),
      prefixIcon: HeroIcon(icon, style: HeroIconStyle.outline, color: Colors.grey),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey[300]!),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.secondary),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red),
      ),
    );
  }

  Widget _buildImageUpload({
    required bool isLogo,
    required File? image,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: isLogo ? 120 : 160,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[300]!),
        ),
        child: image != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                image,
                fit: BoxFit.cover,
              ),
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                HeroIcon(
                  isLogo ? HeroIcons.photo : HeroIcons.camera,
                  style: HeroIconStyle.outline,
                  color: Colors.grey,
                  size: 32,
                ),
                const SizedBox(height: 8),
                Text(
                  isLogo ? 'Upload Logo' : 'Upload Banner',
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isLogo ? 'Recommended: 512x512px' : 'Recommended: 1024x512px',
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
      ),
    );
  }

  Future<void> _handleContinue() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isLoading = true);

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final databaseService = Provider.of<DatabaseService>(context, listen: false);

      if (authProvider.user != null) {
        // Create business profile data
        final businessData = {
          'user_type': 'business',
          'business_name': _businessNameController.text.trim(),
          'business_type': _selectedBusinessType,
          'year_established': int.parse(_yearEstablishedController.text.trim()),
          'location_text': _locationController.text.trim(), // Use location_text for compatibility
          'business_email': _emailController.text.trim(),
          'website': _websiteController.text.trim().isNotEmpty 
              ? _websiteController.text.trim() 
              : null,
          'business_description': _descriptionController.text.trim(),
          'business_verified': false,
          'verification_status': 'unverified',
          'kyc_completed': true,
          'kyc_completed_at': DateTime.now().toIso8601String(),
        };

        // Update user profile with business data
        await databaseService.updateProfile(authProvider.user!.id, businessData);

        // TODO: Upload logo and banner images to storage if provided
        // This would require implementing image upload functionality

        if (mounted) {
          context.go('/verification');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Business profile created. Verify your CAC to unlock B2B.',
              ),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 4),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error creating business profile: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }
}
