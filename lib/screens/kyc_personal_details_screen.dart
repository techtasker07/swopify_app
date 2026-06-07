import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/nigerian_locations.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons/heroicons.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/database_service.dart';

class KycPersonalDetailsScreen extends StatefulWidget {
  const KycPersonalDetailsScreen({super.key});

  @override
  State<KycPersonalDetailsScreen> createState() =>
      _KycPersonalDetailsScreenState();
}

class _KycPersonalDetailsScreenState extends State<KycPersonalDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _locationController = TextEditingController();
  final _bioController = TextEditingController();

  String? _selectedGender;
  DateTime? _selectedDateOfBirth;
  final List<String> _selectedInterests = [];
  bool _isLoading = false;

  String? _selectedState;
  String? _selectedLga;
  List<String> _states = [];
  List<String> _lgas = [];
  bool _loadingStates = true;
  bool _loadingLgas = false;

  final List<String> _genderOptions = [
    'Male',
    'Female',
    'Other',
    'Prefer not to say',
  ];

  final List<String> _interestOptions = [
    'Electronics & Gadgets',
    'Fashion & Clothing',
    'Home & Garden',
    'Books & Media',
    'Sports & Fitness',
    'Arts & Crafts',
    'Automotive',
    'Health & Beauty',
    'Food & Beverages',
    'Toys & Games',
    'Music & Instruments',
    'Photography',
    'Travel & Tourism',
    'Education & Learning',
    'Business Services',
  ];

  @override
  void initState() {
    super.initState();
    _loadStates();
  }

  Future<void> _loadStates() async {
    final db = Provider.of<DatabaseService>(context, listen: false);
    final states = await db.getNigerianStates();
    if (mounted) {
      setState(() {
        _states = states;
        _loadingStates = false;
      });
    }
  }

  Future<void> _loadLgas(String state) async {
    setState(() {
      _loadingLgas = true;
      _lgas = [];
      _selectedLga = null;
    });
    final db = Provider.of<DatabaseService>(context, listen: false);
    final lgas = await db.getNigerianLGAs(state);
    if (mounted) {
      setState(() {
        _lgas = lgas.isNotEmpty ? lgas : NigerianLocations.getLGAs(state);
        _loadingLgas = false;
      });
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _locationController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('Personal Details'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const HeroIcon(
            HeroIcons.arrowLeft,
            style: HeroIconStyle.outline,
          ),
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
                        'Tell us about yourself',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),

                      const SizedBox(height: 12),

                      const Text(
                        'This information helps us personalize your experience and connect you with relevant trading opportunities. You can skip identity verification for now, but BVN or NIN verification is required before you add an item or make a swap.',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                          height: 1.5,
                        ),
                      ),

                      const SizedBox(height: 32),

                      // Phone Number
                      _buildSectionTitle('Phone Number'),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: _inputDecoration(
                          'Enter your phone number',
                          HeroIcons.phone,
                        ),
                        validator: (value) {
                          if (value?.isEmpty ?? true) {
                            return 'Phone number is required';
                          }
                          if (!RegExp(r'^\+?[\d\s\-\(\)]+$').hasMatch(value!)) {
                            return 'Please enter a valid phone number';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 24),

                      // Gender
                      _buildSectionTitle('Gender'),
                      DropdownButtonFormField<String>(
                        value: _selectedGender,
                        decoration: _inputDecoration(
                          'Select your gender',
                          HeroIcons.userCircle,
                        ),
                        items:
                            _genderOptions
                                .map(
                                  (gender) => DropdownMenuItem(
                                    value: gender,
                                    child: Text(gender),
                                  ),
                                )
                                .toList(),
                        onChanged:
                            (value) => setState(() => _selectedGender = value),
                        validator:
                            (value) =>
                                value == null
                                    ? 'Please select your gender'
                                    : null,
                      ),

                      const SizedBox(height: 24),

                      // Date of Birth
                      _buildSectionTitle('Date of Birth'),
                      GestureDetector(
                        onTap: _selectDateOfBirth,
                        child: AbsorbPointer(
                          child: TextFormField(
                            decoration: _inputDecoration(
                              _selectedDateOfBirth != null
                                  ? '${_selectedDateOfBirth!.day}/${_selectedDateOfBirth!.month}/${_selectedDateOfBirth!.year}'
                                  : 'Select your date of birth',
                              HeroIcons.calendar,
                            ),
                            validator:
                                (value) =>
                                    _selectedDateOfBirth == null
                                        ? 'Please select your date of birth'
                                        : null,
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Location - State
                      _buildSectionTitle('State'),
                      _loadingStates
                          ? const LinearProgressIndicator()
                          : DropdownButtonFormField<String>(
                            value: _selectedState,
                            isExpanded: true,
                            decoration: _inputDecoration(
                              'Select your state',
                              HeroIcons.mapPin,
                            ),
                            items:
                                _states
                                    .map(
                                      (s) => DropdownMenuItem(
                                        value: s,
                                        child: Text(s),
                                      ),
                                    )
                                    .toList(),
                            onChanged: (val) {
                              setState(() {
                                _selectedState = val;
                              });
                              if (val != null) _loadLgas(val);
                            },
                            validator:
                                (val) =>
                                    val == null
                                        ? 'Please select your state'
                                        : null,
                          ),

                      const SizedBox(height: 16),

                      // Location - LGA
                      _buildSectionTitle('Local Government Area (LGA)'),
                      _loadingLgas
                          ? const LinearProgressIndicator()
                          : DropdownButtonFormField<String>(
                            value: _selectedLga,
                            isExpanded: true,
                            decoration: _inputDecoration(
                              _selectedState == null
                                  ? 'Select state first'
                                  : 'Select your LGA',
                              HeroIcons.mapPin,
                            ),
                            items:
                                _lgas
                                    .map(
                                      (l) => DropdownMenuItem(
                                        value: l,
                                        child: Text(l),
                                      ),
                                    )
                                    .toList(),
                            onChanged:
                                _selectedState == null
                                    ? null
                                    : (val) =>
                                        setState(() => _selectedLga = val),
                            validator:
                                (val) =>
                                    val == null
                                        ? 'Please select your LGA'
                                        : null,
                          ),

                      const SizedBox(height: 24),

                      // Bio
                      _buildSectionTitle('Bio (Optional)'),
                      TextFormField(
                        controller: _bioController,
                        maxLines: 3,
                        decoration: _inputDecoration(
                          'Tell others about yourself and what you\'re interested in trading...',
                          HeroIcons.documentText,
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Interests
                      _buildSectionTitle('Trading Interests'),
                      const Text(
                        'Select categories you\'re interested in (choose at least 3)',
                        style: TextStyle(fontSize: 14, color: Colors.grey),
                      ),

                      const SizedBox(height: 12),

                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children:
                            _interestOptions.map((interest) {
                              final isSelected = _selectedInterests.contains(
                                interest,
                              );
                              return GestureDetector(
                                onTap: () => _toggleInterest(interest),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        isSelected
                                            ? AppColors.secondary
                                            : Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color:
                                          isSelected
                                              ? AppColors.secondary
                                              : Colors.grey[300]!,
                                    ),
                                  ),
                                  child: Text(
                                    interest,
                                    style: TextStyle(
                                      color:
                                          isSelected
                                              ? Colors.white
                                              : Colors.grey[700],
                                      fontSize: 14,
                                      fontWeight:
                                          isSelected
                                              ? FontWeight.w500
                                              : FontWeight.normal,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                      ),

                      if (_selectedInterests.length < 3)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Please select at least 3 interests',
                            style: TextStyle(
                              color: Colors.red[600],
                              fontSize: 12,
                            ),
                          ),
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
                child:
                    _isLoading
                        ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                        : const Text(
                          'Complete Setup',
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
      prefixIcon: HeroIcon(
        icon,
        style: HeroIconStyle.outline,
        color: Colors.grey,
      ),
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

  void _toggleInterest(String interest) {
    setState(() {
      if (_selectedInterests.contains(interest)) {
        _selectedInterests.remove(interest);
      } else {
        _selectedInterests.add(interest);
      }
    });
  }

  Future<void> _selectDateOfBirth() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().subtract(const Duration(days: 365 * 18)),
      firstDate: DateTime.now().subtract(const Duration(days: 365 * 100)),
      lastDate: DateTime.now().subtract(const Duration(days: 365 * 13)),
    );

    if (date != null) {
      setState(() => _selectedDateOfBirth = date);
    }
  }

  Future<void> _handleContinue() async {
    if (!_formKey.currentState!.validate() || _selectedInterests.length < 3) {
      if (_selectedInterests.length < 3) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please select at least 3 interests'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    setState(() => _isLoading = true);

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );

      if (authProvider.user != null) {
        await databaseService.updateProfile(authProvider.user!.id, {
          'user_type': 'personal',
          'phone': _phoneController.text.trim(),
          'gender': _selectedGender,
          'date_of_birth': _selectedDateOfBirth?.toIso8601String(),
          'location_text': _locationController.text.trim(),
          'state': _selectedState,
          'lga': _selectedLga,
          'location':
              _selectedState != null
                  ? (_selectedLga != null
                      ? '$_selectedLga, $_selectedState'
                      : _selectedState)
                  : _locationController.text.trim(),
          'bio': _bioController.text.trim(),
          'interests': _selectedInterests,
          'kyc_completed': true,
          'kyc_completed_at': DateTime.now().toIso8601String(),
        });

        if (mounted) {
          context.go('/verification');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Profile setup completed. Verify BVN or NIN to unlock listings and swaps.',
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error completing setup: $e'),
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
