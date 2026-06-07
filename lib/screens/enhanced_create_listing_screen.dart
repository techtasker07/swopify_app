import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:heroicons/heroicons.dart';
import 'dart:io';
import '../services/database_service.dart';
import '../providers/auth_provider.dart';
import '../utils/verification_guard.dart';

class EnhancedCreateListingScreen extends StatefulWidget {
  final String? initialMarketType;
  
  const EnhancedCreateListingScreen({super.key, this.initialMarketType});

  @override
  State<EnhancedCreateListingScreen> createState() => _EnhancedCreateListingScreenState();
}

class _EnhancedCreateListingScreenState extends State<EnhancedCreateListingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _locationController = TextEditingController();
  final _tagsController = TextEditingController();
  final _lookingForController = TextEditingController();
  
  String _marketType = 'P2P'; // P2P or B2B
  String _listingType = 'Physical Item'; // Physical Item or Service
  String _selectedCategory = 'Electronics';
  String _selectedCondition = 'Good';
  String _selectedDuration = '1 Hour';
  bool _isSubmitting = false;
  bool _openToAllOffers = false;
  bool _acceptTradeCoins = true;
  bool _acceptTimeCredits = true;
  bool _hasBusinessProfile = false;
  
  final List<File> _selectedImages = [];
  final ImagePicker _picker = ImagePicker();

  // P2P Categories
  final Map<String, List<String>> _p2pCategories = {
    'Physical Item': [
      'Electronics',
      'Clothing',
      'Books',
      'Sports',
      'Home & Garden',
      'Vehicles',
      'Tools',
      'Music',
      'Toys & Games',
      'Art & Crafts',
      'Other',
    ],
    'Service': [
      'Home Services',
      'Tutoring & Education',
      'Health & Wellness',
      'Tech Support',
      'Transportation',
      'Pet Services',
      'Beauty Services',
      'Food Services',
      'Other Services',
    ],
  };

  // B2B Categories
  final Map<String, List<String>> _b2bCategories = {
    'Physical Item': [
      'Office Equipment',
      'Industrial Machinery',
      'Business Furniture',
      'Technology Hardware',
      'Manufacturing Equipment',
      'Medical Equipment',
      'Construction Materials',
      'Automotive Parts',
      'Other Business Items',
    ],
    'Service': [
      'Professional Services',
      'Legal Services',
      'Accounting & Finance',
      'Business Consulting',
      'Marketing & Advertising',
      'IT & Software Development',
      'Construction & Trades',
      'Logistics & Transportation',
      'Training & Education',
      'Design & Creative',
      'Other Professional Services',
    ],
  };

  final List<String> _conditions = [
    'New',
    'Like New',
    'Good',
    'Fair',
    'Poor',
  ];

  final List<String> _durations = [
    '30 Minutes',
    '1 Hour',
    '2 Hours',
    '3 Hours',
    '4 Hours',
    'Half Day',
    'Full Day',
    'Flexible',
  ];

  @override
  void initState() {
    super.initState();
    _checkBusinessProfile();
    _initializeMarketType();
  }

  void _initializeMarketType() {
    // Set initial market type based on parameter
    if (widget.initialMarketType == 'business' || widget.initialMarketType == 'B2B') {
      setState(() {
        _marketType = 'B2B';
        // Reset category to first available B2B category
        final categories = _b2bCategories[_listingType] ?? [];
        if (categories.isNotEmpty) {
          _selectedCategory = categories.first;
        }
      });
    } else {
      // Default to P2P
      setState(() {
        _marketType = 'P2P';
        // Reset category to first available P2P category
        final categories = _p2pCategories[_listingType] ?? [];
        if (categories.isNotEmpty) {
          _selectedCategory = categories.first;
        }
      });
    }
  }

  Future<void> _checkBusinessProfile() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(context, listen: false);

    if (authProvider.user != null) {
      try {
        final profile = await databaseService.getProfile(authProvider.user!.id);
        final isBusinessVerified =
            await VerificationGuard.hasBusinessVerification(
          userId: authProvider.user!.id,
        );
        setState(() {
          _hasBusinessProfile =
              profile?['user_type'] == 'business' && isBusinessVerified;
        });
      } catch (e) {
        print('Error checking business profile: $e');
      }
    }
  }

  List<String> get _currentCategories {
    final categories = _marketType == 'P2P' ? _p2pCategories : _b2bCategories;
    return categories[_listingType] ?? [];
  }

  void _onMarketTypeChanged(String newMarketType) {
    setState(() {
      _marketType = newMarketType;
      // Reset category to first available category when market type changes
      final categories = _marketType == 'P2P' ? _p2pCategories : _b2bCategories;
      final newCategories = categories[_listingType] ?? [];
      if (newCategories.isNotEmpty) {
        _selectedCategory = newCategories.first;
      } else {
        // Fallback to a default category if none available
        _selectedCategory = 'Other';
      }
    });
  }

  void _onListingTypeChanged(String newListingType) {
    setState(() {
      _listingType = newListingType;
      // Reset category to first available category when listing type changes
      final categories = _marketType == 'P2P' ? _p2pCategories : _b2bCategories;
      final newCategories = categories[_listingType] ?? [];
      if (newCategories.isNotEmpty) {
        _selectedCategory = newCategories.first;
      }
    });
  }

  Future<void> _pickImages() async {
    if (_selectedImages.length >= 8) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Maximum 8 images allowed')),
        );
      }
      return;
    }

    final List<XFile> images = await _picker.pickMultiImage(
      maxWidth: 1920,
      maxHeight: 1920,
      imageQuality: 85,
    );

    if (images.isNotEmpty) {
      setState(() {
        for (var image in images) {
          if (_selectedImages.length < 8) {
            _selectedImages.add(File(image.path));
          }
        }
      });
    }
  }

  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }

  Future<void> _createListing() async {
    if (!_formKey.currentState!.validate()) return;

    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You must be logged in to create a listing')),
        );
      }
      return;
    }

    final canCreate =
        _marketType == 'B2B'
            ? await VerificationGuard.ensureBusinessVerification(
              context,
              action: 'create B2B listings',
            )
            : await VerificationGuard.ensureAccountVerification(
              context,
              action: 'add an item or service',
            );
    if (!canCreate) return;

    setState(() => _isSubmitting = true);

    final databaseService = Provider.of<DatabaseService>(context, listen: false);

    try {
      // Parse tags and preferred items
      final tags = _tagsController.text
          .split(',')
          .map((tag) => tag.trim())
          .where((tag) => tag.isNotEmpty)
          .toList();

      final preferredItems = _lookingForController.text.trim();

      final listingData = {
        'seller_id': user.id,
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'category': _selectedCategory,
        'main_category': _listingType,
        'type': _listingType == 'Physical Item' ? 'item' : 'service',
        'business_type': _marketType, // P2P or B2B
        'price': double.tryParse(_priceController.text) ?? 0,
        'location': _locationController.text.trim(),
        'is_available': true,
        'tags': tags,
        'preferred_items': preferredItems.isNotEmpty ? [preferredItems] : [],
        'metadata': {
          'market_type': _marketType,
          'listing_type_label': _listingType,
          'open_to_all_offers': _openToAllOffers,
          'accept_trade_coins': _acceptTradeCoins,
          'accept_time_credits': _acceptTimeCredits,
        },
      };

      // Add type-specific fields
      if (_listingType == 'Physical Item') {
        listingData['condition'] = _selectedCondition;
      } else {
        listingData['duration_hours'] = _getDurationHours(_selectedDuration);
      }

      // Upload images to Supabase Storage
      final supabase = Supabase.instance.client;
      final List<String> imageUrls = [];

      for (var i = 0; i < _selectedImages.length; i++) {
        final file = _selectedImages[i];
        final bytes = await file.readAsBytes();
        final fileExt = file.path.split('.').last.toLowerCase();
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final fileName = 'listing_${timestamp}_$i.$fileExt';
        final filePath = '${user.id}/listings/$fileName';

        await supabase.storage.from('listing-images').uploadBinary(
              filePath,
              bytes,
              fileOptions: FileOptions(
                contentType: fileExt == 'jpg' || fileExt == 'jpeg'
                    ? 'image/jpeg'
                    : 'image/$fileExt',
              ),
            );

        final publicUrl =
            supabase.storage.from('listing-images').getPublicUrl(filePath);
        imageUrls.add(publicUrl);
      }

      if (imageUrls.isNotEmpty) {
        listingData['images'] = imageUrls;
      }

      await databaseService.createListing(listingData);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$_marketType listing created successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        context.go(_marketType == 'B2B' ? '/b2b' : '/listings');
      }
    } catch (e, stackTrace) {
      debugPrint('Error creating listing: $e');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        String message = 'Unable to create listing. Please try again.';
        if (e is PostgrestException) {
          message = 'Database error: ${e.message}';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  double _getDurationHours(String duration) {
    switch (duration) {
      case '30 Minutes':
        return 0.5;
      case '1 Hour':
        return 1.0;
      case '2 Hours':
        return 2.0;
      case '3 Hours':
        return 3.0;
      case '4 Hours':
        return 4.0;
      case 'Half Day':
        return 4.0;
      case 'Full Day':
        return 8.0;
      case 'Flexible':
        return 1.0;
      default:
        return 1.0;
    }
  }

  int _currentStep = 0;
  final PageController _pageController = PageController();

  final List<String> _stepTitles = ['Market', 'Type', 'Photos', 'Details', 'Trade'];
  final List<dynamic> _stepIcons = [
    HeroIcons.buildingOffice2,
    HeroIcons.squares2x2,
    HeroIcons.photo,
    HeroIcons.documentText,
    HeroIcons.arrowsRightLeft,
  ];

  @override
  void dispose() {
    _pageController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _locationController.dispose();
    _tagsController.dispose();
    _lookingForController.dispose();
    super.dispose();
  }

  void _goToStep(int step) {
    if (step >= 0 && step <= 4) {
      setState(() => _currentStep = step);
      _pageController.animateToPage(
        step,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _handleContinue() {
    if (_currentStep < 4) {
      _goToStep(_currentStep + 1);
    } else {
      _createListing();
    }
  }

  void _handleBack() {
    if (_currentStep > 0) {
      _goToStep(_currentStep - 1);
    } else {
      // Navigate back based on initial market type
      if (widget.initialMarketType == 'business' || widget.initialMarketType == 'B2B') {
        context.go('/b2b');
      } else {
        context.go('/dashboard');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: 48.0,
        leading: IconButton(
          icon: const HeroIcon(HeroIcons.arrowLeft, style: HeroIconStyle.outline, size: 20),
          onPressed: () {
            // Navigate back based on initial market type
            if (widget.initialMarketType == 'business' || widget.initialMarketType == 'B2B') {
              context.go('/b2b');
            } else {
              context.go('/dashboard');
            }
          },
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Create Listing',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                    fontSize: 15,
                  ),
            ),
            Text(
              'Step ${_currentStep + 1} of 5: ${_stepTitles[_currentStep]}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey[600],
                    fontSize: 11,
                  ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(90),
          child: Container(
            color: Colors.white,
            child: Column(
              children: [
                // Progress bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (_currentStep + 1) / 5,
                      minHeight: 5,
                      backgroundColor: Colors.grey[200],
                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.secondary),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                // Step indicators
                SizedBox(
                  height: 55,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: 5,
                    itemBuilder: (context, index) {
                      final isActive = index == _currentStep;
                      final isCompleted = index < _currentStep;
                      return GestureDetector(
                        onTap: () => _goToStep(index),
                        child: Container(
                          margin: const EdgeInsets.only(right: 12),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: isActive
                                ? AppColors.secondary.withOpacity(0.1)
                                : isCompleted
                                    ? Colors.green.withOpacity(0.1)
                                    : Colors.transparent,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: isActive
                                  ? AppColors.secondary
                                  : isCompleted
                                      ? Colors.green
                                      : Colors.grey[300]!,
                              width: 2,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isCompleted)
                                const HeroIcon(
                                  HeroIcons.checkCircle,
                                  style: HeroIconStyle.solid,
                                  size: 18,
                                  color: Colors.green,
                                )
                              else
                                HeroIcon(
                                  _stepIcons[index],
                                  style: HeroIconStyle.outline,
                                  size: 18,
                                  color: isActive ? AppColors.secondary : Colors.grey[600],
                                ),
                              const SizedBox(width: 6),
                              Text(
                                _stepTitles[index],
                                style: TextStyle(
                                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                                  color: isActive
                                      ? AppColors.secondary
                                      : isCompleted
                                          ? Colors.green
                                          : Colors.grey[600],
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (index) {
                  setState(() => _currentStep = index);
                },
                children: [
                  _buildStepPage(_buildMarketStep()),
                  _buildStepPage(_buildTypeStep()),
                  _buildStepPage(_buildPhotosStep()),
                  _buildStepPage(_buildDetailsStep()),
                  _buildStepPage(_buildTradeStep()),
                ],
              ),
            ),
            // Bottom action buttons
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: SafeArea(
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _handleBack,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          side: const BorderSide(color: AppColors.secondary),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const HeroIcon(
                              HeroIcons.chevronLeft,
                              style: HeroIconStyle.outline,
                              size: 20,
                              color: AppColors.secondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _currentStep == 0 ? 'Cancel' : 'Back',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.secondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isSubmitting ? null : _handleContinue,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.secondary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    _currentStep == 4 ? 'Create Listing' : 'Continue',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  HeroIcon(
                                    _currentStep == 4 ? HeroIcons.check : HeroIcons.chevronRight,
                                    style: HeroIconStyle.outline,
                                    size: 20,
                                    color: Colors.white,
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepPage(Widget content) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16), // Reduced from 24
      child: content,
    );
  }

  Widget _buildMarketStep() {
    return Column(
      children: [
        const SizedBox(height: 20), // Reduced from 40
        Text(
          'Choose Your Market',
          style: Theme.of(context).textTheme.titleLarge?.copyWith( // Reduced from headlineSmall
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
        ),
        const SizedBox(height: 8), // Reduced from 12
        Text(
          'Select whether you want to list for personal trading or business marketplace',
          style: Theme.of(context).textTheme.bodySmall?.copyWith( // Reduced from bodyMedium
                color: Colors.grey[600],
              ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24), // Reduced from 40
        _MarketTypeCard(
          icon: HeroIcons.users,
          title: 'P2P Marketplace',
          subtitle: 'Personal Trading',
          description: 'Trade personal items and services with individuals in your community',
          features: [
            'Personal item exchanges',
            'Individual service trading',
            'Community-based trading',
            'Casual transactions',
          ],
          isSelected: _marketType == 'P2P',
          onTap: () => _onMarketTypeChanged('P2P'),
        ),
        const SizedBox(height: 16), // Reduced from 20
        _MarketTypeCard(
          icon: HeroIcons.buildingOffice,
          title: 'B2B Marketplace',
          subtitle: 'Business Trading',
          description: 'Professional business-to-business services and products',
          features: [
            'Professional services',
            'Business equipment',
            'Commercial transactions',
            'Verified businesses only',
          ],
          isSelected: _marketType == 'B2B',
          isEnabled: _hasBusinessProfile,
          onTap: _hasBusinessProfile
              ? () => _onMarketTypeChanged('B2B')
              : () => _showBusinessProfileRequired(),
        ),
      ],
    );
  }

  void _showBusinessProfileRequired() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Business Profile Required'),
        content: const Text(
          'To create B2B listings, you need to verify your CAC. Would you like to verify now?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              context.push('/verification');
            },
            child: const Text('Verify CAC'),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeStep() {
    return Column(
      children: [
        const SizedBox(height: 20), // Reduced from 40
        Text(
          'What are you listing?',
          style: Theme.of(context).textTheme.titleLarge?.copyWith( // Reduced from headlineSmall
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
        ),
        const SizedBox(height: 8), // Reduced from 12
        Text(
          'Choose the type of listing you want to create',
          style: Theme.of(context).textTheme.bodySmall?.copyWith( // Reduced from bodyMedium
                color: Colors.grey[600],
              ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 32), // Reduced from 60
        Row(
          children: [
            Expanded(
              child: _CircularTypeButton(
                icon: HeroIcons.cube,
                style: HeroIconStyle.outline,
                label: 'Physical Item',
                color: AppColors.secondary,
                isSelected: _listingType == 'Physical Item',
                isPulsing: _listingType == 'Physical Item',
                onTap: () {
                  setState(() {
                    _listingType = 'Physical Item';
                    final newCategories = _currentCategories;
                    if (newCategories.isNotEmpty) {
                      _selectedCategory = newCategories.first;
                    }
                  });
                },
              ),
            ),
            const SizedBox(width: 16), // Reduced from 20
            Expanded(
              child: _CircularTypeButton(
                icon: HeroIcons.wrenchScrewdriver,
                style: HeroIconStyle.outline,
                label: 'Service',
                color: const Color(0xFF10B981),
                isSelected: _listingType == 'Service',
                isPulsing: _listingType == 'Service',
                onTap: () {
                  setState(() {
                    _listingType = 'Service';
                    final newCategories = _currentCategories;
                    if (newCategories.isNotEmpty) {
                      _selectedCategory = newCategories.first;
                    }
                  });
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPhotosStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Add Photos',
          style: Theme.of(context).textTheme.titleMedium?.copyWith( // Reduced from titleLarge
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
        ),
        const SizedBox(height: 6), // Reduced from 8
        Text(
          'Add up to 8 high-quality photos. The first photo will be your cover image.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith( // Reduced from bodyMedium
                color: Colors.grey[600],
              ),
        ),
        const SizedBox(height: 16), // Reduced from 24
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 8, // Reduced from 12
            mainAxisSpacing: 8, // Reduced from 12
            childAspectRatio: 1,
          ),
          itemCount: _selectedImages.length + (_selectedImages.length < 8 ? 1 : 0),
          itemBuilder: (context, index) {
            if (index < _selectedImages.length) {
              return Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12), // Reduced from 16
                      image: DecorationImage(
                        image: FileImage(_selectedImages[index]),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  if (index == 0)
                    Positioned(
                      top: 6, // Reduced from 8
                      left: 6, // Reduced from 8
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3), // Reduced padding
                        decoration: BoxDecoration(
                          color: AppColors.secondary,
                          borderRadius: BorderRadius.circular(8), // Reduced from 12
                        ),
                        child: const Text(
                          'Cover',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9, // Reduced from 10
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 6, // Reduced from 8
                    right: 6, // Reduced from 8
                    child: GestureDetector(
                      onTap: () => _removeImage(index),
                      child: Container(
                        width: 24, // Reduced from 28
                        height: 24, // Reduced from 28
                        decoration: BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: const HeroIcon(
                          HeroIcons.xMark,
                          style: HeroIconStyle.outline,
                          size: 14, // Reduced from 16
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            } else {
              return GestureDetector(
                onTap: _pickImages,
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: AppColors.secondary,
                      width: 2,
                      style: BorderStyle.solid,
                    ),
                    borderRadius: BorderRadius.circular(12), // Reduced from 16
                    color: AppColors.secondary.withOpacity(0.05),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      HeroIcon(
                        HeroIcons.plus,
                        style: HeroIconStyle.outline,
                        color: AppColors.secondary,
                        size: 28, // Reduced from 32
                      ),
                      SizedBox(height: 6), // Reduced from 8
                      Text(
                        'Add Photo',
                        style: TextStyle(
                          color: AppColors.secondary,
                          fontSize: 11, // Reduced from 12
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
          },
        ),
      ],
    );
  }

  Widget _buildDetailsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Listing Details',
          style: Theme.of(context).textTheme.titleMedium?.copyWith( // Reduced from titleLarge
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
        ),
        const SizedBox(height: 16), // Reduced from 24
        _buildTextField(
          controller: _titleController,
          label: 'Title',
          hint: _listingType == 'Physical Item'
              ? 'e.g., iPhone 13 Pro Max - Excellent Condition'
              : 'e.g., Professional Web Development Services',
          icon: HeroIcons.documentText,
          validator: (value) {
            if (value?.isEmpty ?? true) return 'Please enter a title';
            if (value!.length < 5) return 'Title must be at least 5 characters';
            return null;
          },
        ),
        const SizedBox(height: 16), // Reduced from 20
        _buildTextField(
          controller: _descriptionController,
          label: 'Description',
          hint: 'Provide detailed information about your ${_listingType.toLowerCase()}...',
          icon: HeroIcons.documentText,
          maxLines: 4,
          validator: (value) {
            if (value?.isEmpty ?? true) return 'Please enter a description';
            if (value!.length < 20) return 'Description must be at least 20 characters';
            return null;
          },
        ),
        const SizedBox(height: 16), // Reduced from 20
        _buildDropdown(
          value: _selectedCategory,
          label: 'Category',
          icon: HeroIcons.tag,
          items: _currentCategories,
          onChanged: (value) => setState(() => _selectedCategory = value!),
        ),
        if (_listingType == 'Physical Item') ...[
          const SizedBox(height: 16), // Reduced from 20
          _buildDropdown(
            value: _selectedCondition,
            label: 'Condition',
            icon: HeroIcons.star,
            items: _conditions,
            onChanged: (value) => setState(() => _selectedCondition = value!),
          ),
        ] else ...[
          const SizedBox(height: 16), // Reduced from 20
          _buildDropdown(
            value: _selectedDuration,
            label: 'Service Duration',
            icon: HeroIcons.clock,
            items: _durations,
            onChanged: (value) => setState(() => _selectedDuration = value!),
          ),
        ],
        const SizedBox(height: 16), // Reduced from 20
        _buildTextField(
          controller: _priceController,
          label: 'Estimated Value (₦)',
          hint: '0.00',
          icon: HeroIcons.currencyDollar,
          keyboardType: TextInputType.number,
          validator: (value) {
            if (value?.isEmpty ?? true) return 'Please enter an estimated value';
            if (double.tryParse(value!) == null) return 'Please enter a valid number';
            return null;
          },
        ),
        const SizedBox(height: 16), // Reduced from 20
        _buildTextField(
          controller: _locationController,
          label: 'Location',
          hint: 'e.g., Lagos, Nigeria',
          icon: HeroIcons.mapPin,
          validator: (value) {
            if (value?.isEmpty ?? true) return 'Please enter a location';
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildTradeStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Trade Preferences',
          style: Theme.of(context).textTheme.titleMedium?.copyWith( // Reduced from titleLarge
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
        ),
        const SizedBox(height: 16), // Reduced from 24
        _buildTextField(
          controller: _lookingForController,
          label: 'What are you looking for?',
          hint: 'Describe what you\'d like to trade for...',
          icon: HeroIcons.magnifyingGlass,
          maxLines: 3,
        ),
        const SizedBox(height: 16), // Reduced from 24
        Text(
          'Payment Options',
          style: Theme.of(context).textTheme.titleSmall?.copyWith( // Reduced from titleMedium
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
        ),
        const SizedBox(height: 12), // Reduced from 16
        _buildCheckboxTile(
          value: _openToAllOffers,
          title: 'Open to all trade offers',
          onChanged: (value) => setState(() => _openToAllOffers = value ?? false),
        ),
        _buildCheckboxTile(
          value: _acceptTradeCoins,
          title: 'Accept Trade Coins as payment',
          onChanged: (value) => setState(() => _acceptTradeCoins = value ?? true),
        ),
        if (_listingType == 'Service')
          _buildCheckboxTile(
            value: _acceptTimeCredits,
            title: 'Accept Time Credits as payment',
            onChanged: (value) => setState(() => _acceptTimeCredits = value ?? true),
          ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required HeroIcons icon,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: HeroIcon(icon, style: HeroIconStyle.outline, color: Colors.grey[600]),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.secondary, width: 2),
        ),
        filled: true,
        fillColor: Colors.white,
      ),
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: validator,
    );
  }

  Widget _buildDropdown({
    required String value,
    required String label,
    required HeroIcons icon,
    required List<String> items,
    required void Function(String?) onChanged,
  }) {
    // Ensure the current value exists in the items list, otherwise use the first item
    final safeValue = items.contains(value) ? value : (items.isNotEmpty ? items.first : null);
    
    return DropdownButtonFormField<String>(
      value: safeValue,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: HeroIcon(icon, style: HeroIconStyle.outline, color: Colors.grey[600]),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.secondary, width: 2),
        ),
        filled: true,
        fillColor: Colors.white,
      ),
      items: items.map((item) => DropdownMenuItem(value: item, child: Text(item))).toList(),
      onChanged: onChanged,
    );
  }

  Widget _buildCheckboxTile({
    required bool value,
    required String title,
    required void Function(bool?) onChanged,
  }) {
    return CheckboxListTile(
      value: value,
      onChanged: onChanged,
      title: Text(title),
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      activeColor: AppColors.secondary,
    );
  }
}

class _MarketTypeCard extends StatelessWidget {
  final HeroIcons icon;
  final String title;
  final String subtitle;
  final String description;
  final List<String> features;
  final bool isSelected;
  final bool isEnabled;
  final VoidCallback onTap;

  const _MarketTypeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.features,
    required this.isSelected,
    this.isEnabled = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isEnabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16), // Reduced from 20
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12), // Reduced from 16
          border: Border.all(
            color: isSelected ? AppColors.secondary : Colors.grey[300]!,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected 
                  ? AppColors.secondary.withOpacity(0.1)
                  : Colors.black.withOpacity(0.05),
              blurRadius: isSelected ? 12 : 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Opacity(
          opacity: isEnabled ? 1.0 : 0.6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10), // Reduced from 12
                    decoration: BoxDecoration(
                      color: isSelected 
                          ? AppColors.secondary.withOpacity(0.1)
                          : Colors.grey[100],
                      borderRadius: BorderRadius.circular(10), // Reduced from 12
                    ),
                    child: HeroIcon(
                      icon,
                      style: HeroIconStyle.outline,
                      color: isSelected ? AppColors.secondary : Colors.grey[600],
                      size: 20, // Reduced from 24
                    ),
                  ),
                  const SizedBox(width: 12), // Reduced from 16
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 16, // Reduced from 18
                                fontWeight: FontWeight.bold,
                                color: isSelected ? AppColors.secondary : Colors.black87,
                              ),
                            ),
                            if (!isEnabled) ...[
                              const SizedBox(width: 6), // Reduced from 8
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3), // Reduced padding
                                decoration: BoxDecoration(
                                  color: Colors.orange,
                                  borderRadius: BorderRadius.circular(10), // Reduced from 12
                                ),
                                child: const Text(
                                  'Requires CAC Verification',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 9, // Reduced from 10
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 12, // Reduced from 14
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isSelected)
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: AppColors.secondary,
                        shape: BoxShape.circle,
                      ),
                      child: const HeroIcon(
                        HeroIcons.check,
                        style: HeroIconStyle.outline,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12), // Reduced from 16
              Text(
                description,
                style: TextStyle(
                  fontSize: 12, // Reduced from 14
                  color: Colors.grey[700],
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12), // Reduced from 16
              Column(
                children: features.map((feature) => Padding(
                  padding: const EdgeInsets.only(bottom: 6), // Reduced from 8
                  child: Row(
                    children: [
                      HeroIcon(
                        HeroIcons.checkCircle,
                        style: HeroIconStyle.solid,
                        color: isSelected ? const Color(0xFF10B981) : Colors.grey[400],
                        size: 14, // Reduced from 16
                      ),
                      const SizedBox(width: 10), // Reduced from 12
                      Text(
                        feature,
                        style: TextStyle(
                          fontSize: 12, // Reduced from 14
                          color: isSelected ? Colors.black87 : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                )).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircularTypeButton extends StatefulWidget {
  final dynamic icon;
  final HeroIconStyle style;
  final String label;
  final Color color;
  final bool isSelected;
  final bool isPulsing;
  final VoidCallback onTap;

  const _CircularTypeButton({
    required this.icon,
    required this.style,
    required this.label,
    required this.color,
    required this.isSelected,
    required this.isPulsing,
    required this.onTap,
  });

  @override
  State<_CircularTypeButton> createState() => _CircularTypeButtonState();
}

class _CircularTypeButtonState extends State<_CircularTypeButton> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _pulseAnimation = Tween<double>(
      begin: 1.0,
      end: 1.1,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    if (widget.isPulsing) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(_CircularTypeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPulsing && !oldWidget.isPulsing) {
      _pulseController.repeat(reverse: true);
    } else if (!widget.isPulsing && oldWidget.isPulsing) {
      _pulseController.stop();
      _pulseController.reset();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: widget.isPulsing ? _pulseAnimation.value : 1.0,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(100),
            child: Container(
              width: 120, // Reduced from 140
              height: 120, // Reduced from 140
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color,
                boxShadow: widget.isSelected
                    ? [
                        BoxShadow(
                          color: widget.color.withOpacity(0.3),
                          blurRadius: 20,
                          spreadRadius: 5,
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  HeroIcon(
                    widget.icon,
                    style: widget.style,
                    size: 40, // Reduced from 48
                    color: Colors.white,
                  ),
                  const SizedBox(height: 6), // Reduced from 8
                  Text(
                    widget.label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12, // Reduced from 14
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
