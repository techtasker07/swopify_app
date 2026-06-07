import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:heroicons/heroicons.dart';
import 'dart:io';
import '../services/database_service.dart';
import 'camera_capture_screen.dart';

class CreateListingScreen extends StatefulWidget {
  const CreateListingScreen({super.key});

  @override
  State<CreateListingScreen> createState() => _CreateListingScreenState();
}

class _CreateListingScreenState extends State<CreateListingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _locationController = TextEditingController();
  final _tagsController = TextEditingController();
  final _lookingForController = TextEditingController();

  String _listingType = 'Physical Item'; // Physical Item or Service
  String _selectedCategory = 'Electronics';
  String _selectedBusinessType = 'P2P'; // For services: P2P or B2B
  String _selectedCondition = 'Good';
  String _selectedDuration = '1 Hour';
  bool _isSubmitting = false;
  bool _openToAllOffers = false;
  bool _acceptTradeCoins = true;
  bool _acceptTimeCredits = true;

  final List<File> _selectedImages = [];
  final ImagePicker _picker = ImagePicker();

  final List<String> _physicalCategories = [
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
  ];

  final List<String> _serviceCategories = [
    'Home Services',
    'Professional Services',
    'Creative Services',
    'Tutoring & Education',
    'Health & Wellness',
    'Tech Support',
    'Transportation',
    'Event Services',
    'Pet Services',
    'Beauty Services',
    'Food Services',
    'Construction & Trades',
    'Marketing & Advertising',
    'Writing & Translation',
    'Other Services',
  ];

  final List<String> _conditions = ['New', 'Like New', 'Good', 'Fair', 'Poor'];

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

  Future<void> _pickImages() async {
    if (_selectedImages.length >= 8) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Maximum 8 images allowed')),
        );
      }
      return;
    }

    // Show options dialog
    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder:
          (context) => Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurfaceVariant.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Add Photo',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _PhotoOptionButton(
                        icon: HeroIcons.camera,
                        label: 'Camera',
                        onTap: () => Navigator.of(context).pop('camera'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _PhotoOptionButton(
                        icon: HeroIcons.photo,
                        label: 'Gallery',
                        onTap: () => Navigator.of(context).pop('gallery'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
    );

    if (result == null) return;

    if (result == 'camera') {
      // Navigate to camera capture screen
      final File? capturedImage = await Navigator.of(context).push<File>(
        MaterialPageRoute(builder: (context) => const CameraCaptureScreen()),
      );

      if (capturedImage != null) {
        setState(() {
          _selectedImages.add(capturedImage);
        });
      }
    } else if (result == 'gallery') {
      // Use image picker for multiple selection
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
          const SnackBar(
            content: Text('You must be logged in to create a listing'),
          ),
        );
      }
      return;
    }

    setState(() => _isSubmitting = true);

    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    try {
      // Parse tags and preferred items
      final tags =
          _tagsController.text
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
        // The actual Postgres column is `type` (item/service). We keep the
        // human-friendly label only in metadata.
        'type': _listingType == 'Physical Item' ? 'item' : 'service',
        'price': double.tryParse(_priceController.text) ?? 0,
        'location': _locationController.text.trim(),
        'is_available': true,
        'tags': tags,
        'preferred_items': preferredItems.isNotEmpty ? [preferredItems] : [],
        'metadata': {
          'listing_type_label': _listingType,
          'open_to_all_offers': _openToAllOffers,
          'accept_trade_coins': _acceptTradeCoins,
          'accept_time_credits': _acceptTimeCredits,
        },
      };

      // Add type-specific fields that map to existing DB columns
      if (_listingType == 'Physical Item') {
        listingData['condition'] = _selectedCondition;
      } else {
        listingData['duration_hours'] = _getDurationHours(_selectedDuration);
        listingData['is_b2b_listing'] = _selectedBusinessType == 'B2B';
      }

      // Upload images to Supabase Storage (listing-images bucket) - only for Physical Items
      final supabase = Supabase.instance.client;
      final List<String> imageUrls = [];

      if (_listingType == 'Physical Item' && _selectedImages.isNotEmpty) {
        for (var i = 0; i < _selectedImages.length; i++) {
          final file = _selectedImages[i];
          final bytes = await file.readAsBytes();
          final fileExt = file.path.split('.').last.toLowerCase();
          final timestamp = DateTime.now().millisecondsSinceEpoch;
          final fileName = 'listing_${timestamp}_$i.$fileExt';
          // Store files under the user id for easier access control.
          final filePath = '${user.id}/listings/$fileName';

          await supabase.storage
              .from('listing-images')
              .uploadBinary(
                filePath,
                bytes,
                fileOptions: FileOptions(
                  contentType:
                      fileExt == 'jpg' || fileExt == 'jpeg'
                          ? 'image/jpeg'
                          : 'image/$fileExt',
                ),
              );

          final publicUrl = supabase.storage
              .from('listing-images')
              .getPublicUrl(filePath);
          imageUrls.add(publicUrl);
        }
      }

      if (imageUrls.isNotEmpty) {
        listingData['images'] = imageUrls;
      }

      debugPrint('Creating listing with data: $listingData');
      await databaseService.createListing(listingData);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Listing created successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        context.go('/listings');
      }
    } catch (e, stackTrace) {
      // Log full error details for debugging while showing a friendly message
      // to the user instead of a raw PostgREST exception.
      debugPrint('Error creating listing: $e');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        String message = 'Unable to create listing. Please try again.';
        if (e is PostgrestException) {
          debugPrint('PostgrestException code: ${e.code}');
          debugPrint('PostgrestException message: ${e.message}');
          debugPrint('PostgrestException details: ${e.details}');

          if (e.code == 'PGRST204') {
            message =
                'There was a server configuration issue while saving your listing. Please try again shortly.';
          } else {
            // Show more specific error for debugging
            message = 'Database error: ${e.message}';
          }
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: Colors.red),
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

  final List<String> _stepTitles = [
    'Type',
    'Photos',
    'Details',
    'Value',
    'Trade',
  ];
  final List<dynamic> _stepIcons = [
    HeroIcons.squares2x2,
    HeroIcons.photo,
    HeroIcons.documentText,
    HeroIcons.currencyDollar,
    HeroIcons.arrowsRightLeft,
  ];

  // Helper methods for step management
  int get _totalSteps => _listingType == 'Service' ? 4 : 5;

  int get _displayStep {
    if (_listingType == 'Service') {
      // For services: Type(0) -> Details(2) -> Value(3) -> Trade(4)
      // Display as: 1 -> 2 -> 3 -> 4
      switch (_currentStep) {
        case 0:
          return 1; // Type
        case 2:
          return 2; // Details
        case 3:
          return 3; // Value
        case 4:
          return 4; // Trade
        default:
          return 1;
      }
    } else {
      // For physical items: normal progression
      return _currentStep + 1;
    }
  }

  String get _currentStepTitle {
    return _stepTitles[_currentStep];
  }

  List<int> get _visibleSteps {
    if (_listingType == 'Service') {
      return [0, 2, 3, 4]; // Skip Photos step
    } else {
      return [0, 1, 2, 3, 4]; // All steps
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToStep(int step) {
    // Skip Photos step for Services
    if (_listingType == 'Service' && step == 1) {
      step = 2; // Skip to Details step
    }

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
    int nextStep = _currentStep + 1;

    // Skip Photos step for Services
    if (_listingType == 'Service' && _currentStep == 0) {
      nextStep = 2; // Skip Photos (step 1), go to Details (step 2)
    }

    if (nextStep <= 4) {
      _goToStep(nextStep);
    } else {
      _createListing();
    }
  }

  void _handleBack() {
    int prevStep = _currentStep - 1;

    // Skip Photos step for Services when going back
    if (_listingType == 'Service' && _currentStep == 2) {
      prevStep = 0; // Skip Photos (step 1), go to Type (step 0)
    }

    if (prevStep >= 0) {
      _goToStep(prevStep);
    } else {
      context.go('/dashboard');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        leading: IconButton(
          icon: const HeroIcon(
            HeroIcons.arrowLeft,
            style: HeroIconStyle.outline,
          ),
          onPressed: () => context.go('/dashboard'),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Create Listing',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            Text(
              'Step $_displayStep of $_totalSteps: $_currentStepTitle',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(80),
          child: Column(
            children: [
              // Progress bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: _displayStep / _totalSteps,
                    minHeight: 6,
                    backgroundColor:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Tab indicators
              SizedBox(
                height: 52,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _visibleSteps.length,
                  itemBuilder: (context, index) {
                    final stepIndex = _visibleSteps[index];
                    final isActive = stepIndex == _currentStep;
                    final isCompleted = _visibleSteps
                        .take(index)
                        .any((step) => step < _currentStep);
                    return GestureDetector(
                      onTap: () => _goToStep(stepIndex),
                      child: Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color:
                              isActive
                                  ? Theme.of(
                                    context,
                                  ).colorScheme.primaryContainer
                                  : isCompleted
                                  ? Theme.of(
                                    context,
                                  ).colorScheme.secondaryContainer
                                  : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color:
                                isActive
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).colorScheme.outline
                                        .withValues(alpha: 0.3),
                            width: isActive ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isCompleted)
                              HeroIcon(
                                HeroIcons.checkCircle,
                                style: HeroIconStyle.solid,
                                size: 20,
                                color: Theme.of(context).colorScheme.secondary,
                              )
                            else
                              HeroIcon(
                                _stepIcons[stepIndex],
                                style: HeroIconStyle.outline,
                                size: 20,
                                color:
                                    isActive
                                        ? Theme.of(context).colorScheme.primary
                                        : Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                              ),
                            const SizedBox(width: 6),
                            Text(
                              _stepTitles[stepIndex],
                              style: Theme.of(
                                context,
                              ).textTheme.bodyMedium?.copyWith(
                                fontWeight:
                                    isActive
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                color:
                                    isActive
                                        ? Theme.of(context).colorScheme.primary
                                        : isCompleted
                                        ? Theme.of(
                                          context,
                                        ).colorScheme.secondary
                                        : Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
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
                physics:
                    const NeverScrollableScrollPhysics(), // Disable swipe, use buttons only
                onPageChanged: (index) {
                  setState(() => _currentStep = index);
                },
                children: [
                  _buildStepPage(_buildTypeStep()),
                  _buildStepPage(_buildPhotosStep()),
                  _buildStepPage(_buildDetailsStep()),
                  _buildStepPage(_buildValueStep()),
                  _buildStepPage(_buildTradeStep()),
                ],
              ),
            ),
            // Bottom action buttons
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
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
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            HeroIcon(
                              HeroIcons.chevronLeft,
                              style: HeroIconStyle.outline,
                              size: 20,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _currentStep == 0 ? 'Cancel' : 'Back',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _isSubmitting ? null : _handleContinue,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child:
                            _isSubmitting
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
                                      _currentStep == 4
                                          ? 'Create Listing'
                                          : 'Continue',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (_currentStep < 4) ...[
                                      const SizedBox(width: 4),
                                      const HeroIcon(
                                        HeroIcons.chevronRight,
                                        style: HeroIconStyle.outline,
                                        size: 20,
                                        color: Colors.white,
                                      ),
                                    ] else ...[
                                      const SizedBox(width: 4),
                                      const HeroIcon(
                                        HeroIcons.check,
                                        style: HeroIconStyle.outline,
                                        size: 20,
                                        color: Colors.white,
                                      ),
                                    ],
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
      padding: const EdgeInsets.all(16),
      child: content,
    );
  }

  Widget _buildTypeStep() {
    return SizedBox(
      height:
          MediaQuery.of(context).size.height *
          0.48, // Take up most of the screen
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 22),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _CircularTypeButton(
                icon: HeroIcons.cube,
                style: HeroIconStyle.outline,
                label: 'Physical Item',
                color: AppColors.secondary,
                isSelected: _listingType == 'Physical Item',
                isPulsing: _listingType == 'Physical Item',
                onTap: () {
                  setState(() {
                    _listingType = 'Physical Item';
                    _selectedCategory = _physicalCategories[0];
                  });
                },
              ),
              const SizedBox(height: 20),
              _CircularTypeButton(
                icon: HeroIcons.wrenchScrewdriver,
                style: HeroIconStyle.outline,
                label: 'Service',
                color: Colors.green,
                isSelected: _listingType == 'Service',
                isPulsing: _listingType == 'Service',
                onTap: () {
                  setState(() {
                    _listingType = 'Service';
                    _selectedCategory = _serviceCategories[0];
                    // Clear images when switching to Service since photos are not needed
                    _selectedImages.clear();
                  });
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPhotosStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Add Photos',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w400,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Add up to 8 photos. First photo will be the cover.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 1,
          ),
          itemCount:
              _selectedImages.length + (_selectedImages.length < 8 ? 1 : 0),
          itemBuilder: (context, index) {
            if (index < _selectedImages.length) {
              return Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      image: DecorationImage(
                        image: FileImage(_selectedImages[index]),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: GestureDetector(
                      onTap: () => _removeImage(index),
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: HeroIcon(
                          HeroIcons.xMark,
                          style: HeroIconStyle.outline,
                          size: 16,
                          color: Theme.of(context).colorScheme.onSurface,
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
                      color: Theme.of(context).colorScheme.outline,
                      width: 2,
                      style: BorderStyle.solid,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    color:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      HeroIcon(
                        HeroIcons.photo,
                        style: HeroIconStyle.outline,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        size: 32,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Add',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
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
          'Basic Information',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _titleController,
          decoration: InputDecoration(
            labelText: 'Title *',
            hintText:
                _listingType == 'Physical Item'
                    ? 'e.g., iPhone 13 Pro Max'
                    : 'e.g., Professional Web Development',
            prefixIcon: const HeroIcon(
              HeroIcons.documentText,
              style: HeroIconStyle.outline,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          validator: (value) {
            if (value?.isEmpty ?? true) {
              return 'Please enter a title';
            }
            if (value!.length < 5) {
              return 'Title must be at least 5 characters';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _descriptionController,
          decoration: InputDecoration(
            labelText: 'Description *',
            hintText: 'Provide detailed information...',
            prefixIcon: const HeroIcon(
              HeroIcons.documentText,
              style: HeroIconStyle.outline,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          maxLines: 4,
          validator: (value) {
            if (value?.isEmpty ?? true) {
              return 'Please enter a description';
            }
            if (value!.length < 20) {
              return 'Description must be at least 20 characters';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          value: _selectedCategory,
          decoration: InputDecoration(
            labelText: 'Category *',
            prefixIcon: const HeroIcon(
              HeroIcons.tag,
              style: HeroIconStyle.outline,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          items:
              (_listingType == 'Physical Item'
                      ? _physicalCategories
                      : _serviceCategories)
                  .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                  .toList(),
          onChanged: (value) {
            setState(() => _selectedCategory = value!);
          },
        ),
        if (_listingType == 'Physical Item') ...[
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            value: _selectedCondition,
            decoration: InputDecoration(
              labelText: 'Condition *',
              prefixIcon: const HeroIcon(
                HeroIcons.star,
                style: HeroIconStyle.outline,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            items:
                _conditions
                    .map(
                      (cond) =>
                          DropdownMenuItem(value: cond, child: Text(cond)),
                    )
                    .toList(),
            onChanged: (value) {
              setState(() => _selectedCondition = value!);
            },
          ),
        ] else ...[
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            value: _selectedDuration,
            decoration: InputDecoration(
              labelText: 'Service Duration *',
              prefixIcon: const HeroIcon(
                HeroIcons.clock,
                style: HeroIconStyle.outline,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            items:
                _durations
                    .map(
                      (dur) => DropdownMenuItem(value: dur, child: Text(dur)),
                    )
                    .toList(),
            onChanged: (value) {
              setState(() => _selectedDuration = value!);
            },
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            value: _selectedBusinessType,
            decoration: InputDecoration(
              labelText: 'Service Type *',
              prefixIcon: const HeroIcon(
                HeroIcons.buildingOffice,
                style: HeroIconStyle.outline,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            items: const [
              DropdownMenuItem(
                value: 'P2P',
                child: Row(
                  children: [
                    HeroIcon(
                      HeroIcons.users,
                      style: HeroIconStyle.outline,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Text('Personal Service (P2P)'),
                  ],
                ),
              ),
              DropdownMenuItem(
                value: 'B2B',
                child: Row(
                  children: [
                    HeroIcon(
                      HeroIcons.buildingOffice,
                      style: HeroIconStyle.outline,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Text('Business Service (B2B)'),
                  ],
                ),
              ),
            ],
            onChanged: (value) {
              setState(() => _selectedBusinessType = value!);
            },
          ),
          if (_selectedBusinessType == 'B2B') ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.secondary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.secondary.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const HeroIcon(
                    HeroIcons.informationCircle,
                    style: HeroIconStyle.outline,
                    color: AppColors.secondary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'B2B services are for business-to-business transactions and will appear in the professional marketplace.',
                      style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildValueStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Value & Location',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _priceController,
          decoration: InputDecoration(
            labelText: 'Estimated Value (₦) *',
            hintText: '0.00',
            prefixIcon: const HeroIcon(
              HeroIcons.currencyDollar,
              style: HeroIconStyle.outline,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          keyboardType: TextInputType.number,
          validator: (value) {
            if (value?.isEmpty ?? true) {
              return 'Please enter an estimated value';
            }
            if (double.tryParse(value!) == null) {
              return 'Please enter a valid number';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _locationController,
          decoration: InputDecoration(
            labelText: 'Location *',
            hintText: 'e.g., Lagos, Nigeria',
            prefixIcon: const HeroIcon(
              HeroIcons.mapPin,
              style: HeroIconStyle.outline,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          validator: (value) {
            if (value?.isEmpty ?? true) {
              return 'Please enter a location';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _tagsController,
          decoration: InputDecoration(
            labelText: 'Tags (Optional)',
            hintText: 'vintage, camera, photography',
            prefixIcon: const HeroIcon(
              HeroIcons.tag,
              style: HeroIconStyle.outline,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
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
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _lookingForController,
          decoration: InputDecoration(
            labelText: 'What are you looking for?',
            hintText:
                'e.g., Looking for vintage records, hiking equipment, or design books',
            prefixIcon: const HeroIcon(
              HeroIcons.magnifyingGlass,
              style: HeroIconStyle.outline,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        CheckboxListTile(
          value: _openToAllOffers,
          onChanged: (value) {
            setState(() => _openToAllOffers = value ?? false);
          },
          title: const Text('Open to all trade offers'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          dense: true,
        ),
        CheckboxListTile(
          value: _acceptTradeCoins,
          onChanged: (value) {
            setState(() => _acceptTradeCoins = value ?? true);
          },
          title: const Text('Accept Trade Coins as payment'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          dense: true,
        ),
        if (_listingType == 'Service') ...[
          CheckboxListTile(
            value: _acceptTimeCredits,
            onChanged: (value) {
              setState(() => _acceptTimeCredits = value ?? true);
            },
            title: const Text('Accept Time Credits'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            dense: true,
          ),
        ],
      ],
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

class _CircularTypeButtonState extends State<_CircularTypeButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void didUpdateWidget(_CircularTypeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPulsing && !oldWidget.isPulsing) {
      _pulseController.repeat(reverse: true);
    } else if (!widget.isPulsing && oldWidget.isPulsing) {
      _pulseController.stop();
      _pulseController.value = 0.0;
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
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color,
                boxShadow:
                    widget.isSelected
                        ? [
                          BoxShadow(
                            color: widget.color.withValues(alpha: 0.3),
                            blurRadius: 20,
                            spreadRadius: 5,
                          ),
                        ]
                        : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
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
                    size: 48,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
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

class _TypeCard extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _TypeCard({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_TypeCard> createState() => _TypeCardState();
}

class _TypeCardState extends State<_TypeCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _handleTap() {
    _animationController.forward().then((_) {
      _animationController.reverse();
    });
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: InkWell(
            onTap: _handleTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              decoration: BoxDecoration(
                color:
                    widget.isSelected
                        ? Theme.of(context).colorScheme.primaryContainer
                        : Theme.of(context).colorScheme.surfaceContainerHighest,
                border: Border.all(
                  color:
                      widget.isSelected
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.outline,
                  width: 2,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow:
                    widget.isSelected
                        ? [
                          BoxShadow(
                            color: Theme.of(
                              context,
                            ).colorScheme.primary.withValues(alpha: 0.1),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                        : null,
              ),
              child: Column(
                children: [
                  Icon(
                    widget.icon,
                    size: 36,
                    color:
                        widget.isSelected
                            ? Theme.of(context).colorScheme.onPrimaryContainer
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.label,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight:
                          widget.isSelected ? FontWeight.w600 : FontWeight.w500,
                      color:
                          widget.isSelected
                              ? Theme.of(context).colorScheme.onPrimaryContainer
                              : Theme.of(context).colorScheme.onSurface,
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

class _PhotoOptionButton extends StatelessWidget {
  final dynamic icon;
  final String label;
  final VoidCallback onTap;

  const _PhotoOptionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
          ),
        ),
        child: Column(
          children: [
            HeroIcon(
              icon,
              style: HeroIconStyle.outline,
              size: 32,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
