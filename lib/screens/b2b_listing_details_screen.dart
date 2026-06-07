import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons/heroicons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/database_service.dart';
import '../utils/currency_formatter.dart';
import '../utils/verification_guard.dart';

class B2BListingDetailsScreen extends StatefulWidget {
  final String listingId;

  const B2BListingDetailsScreen({super.key, required this.listingId});

  @override
  State<B2BListingDetailsScreen> createState() =>
      _B2BListingDetailsScreenState();
}

class _B2BListingDetailsScreenState extends State<B2BListingDetailsScreen> {
  Map<String, dynamic>? _listing;
  bool _isLoading = true;
  bool _isFavorited = false;
  bool _hasBusinessProfile = false;

  @override
  void initState() {
    super.initState();
    _loadListingDetails();
  }

  Future<void> _loadListingDetails() async {
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );
    final user = Supabase.instance.client.auth.currentUser;

    try {
      final listing = await databaseService.getListing(
        int.parse(widget.listingId),
      );

      if (listing != null) {
        setState(() {
          _listing = listing;
        });

        // Check if current user has business profile
        if (user != null) {
          final hasProfile =
              await databaseService.hasBusinessProfile(user.id) &&
              await VerificationGuard.hasBusinessVerification(userId: user.id);
          setState(() {
            _hasBusinessProfile = hasProfile;
          });

          // Check if favorited
          final favorites = await databaseService.getFavorites(user.id);
          setState(() {
            _isFavorited = favorites.any(
              (fav) => fav['listing_id'] == listing['id'],
            );
          });
        }
      }
    } catch (e) {
      print('Error loading B2B listing details: $e');
    }

    setState(() => _isLoading = false);
  }

  Future<void> _toggleFavorite() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      _showLoginRequiredDialog();
      return;
    }

    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    try {
      await databaseService.toggleFavorite(user.id, _listing!['id']);
      setState(() {
        _isFavorited = !_isFavorited;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isFavorited ? 'Added to favorites' : 'Removed from favorites',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to update favorite: $e')));
    }
  }

  Future<void> _contactBusiness() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      _showLoginRequiredDialog();
      return;
    }

    if (!_hasBusinessProfile) {
      _showBusinessProfileRequiredDialog();
      return;
    }

    final sellerId = _listing!['seller_id'];
    if (sellerId == user.id) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You cannot contact your own business')),
      );
      return;
    }

    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    try {
      await databaseService.createConversation(
        [user.id, sellerId],
        listingId: _listing!['id'],
        initialMessage:
            'Hi! I\'m interested in your business service "${_listing!['title']}". Could we discuss the details?',
      );

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Professional inquiry sent! Check your messages.'),
        ),
      );

      context.push('/messages');
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to start conversation: $e')),
      );
    }
  }

  Future<void> _requestQuote() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      _showLoginRequiredDialog();
      return;
    }

    if (!_hasBusinessProfile) {
      _showBusinessProfileRequiredDialog();
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder:
          (context) => Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: QuoteRequestSheet(
              listing: _listing!,
              currentUserId: user.id,
            ),
          ),
    );
  }

  void _showLoginRequiredDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Login Required'),
            content: const Text(
              'Please log in to interact with business listings.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  context.push('/auth');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Login'),
              ),
            ],
          ),
    );
  }

  void _showBusinessProfileRequiredDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Business Profile Required'),
            content: const Text(
              'To interact with B2B listings, you need a business profile with CAC verification.',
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
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Verify CAC'),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_listing == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('B2B Listing'),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Business listing not found',
                style: TextStyle(fontSize: 18, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => context.go('/b2b-listings'),
                child: const Text('Back to B2B Listings'),
              ),
            ],
          ),
        ),
      );
    }

    final listing = _listing!;
    final businessProfile = listing['business_profile'] ?? {};
    final isVerified = businessProfile['verification_status'] == 'verified';

    // Get images
    List<String> imageUrls = [];
    if (listing['listing_images'] != null &&
        listing['listing_images'] is List) {
      final images = listing['listing_images'] as List;
      for (var img in images) {
        if (img['url'] != null) {
          imageUrls.add(img['url']);
        }
      }
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // App Bar with business branding
          SliverAppBar(
            expandedHeight: 120,
            floating: false,
            pinned: true,
            backgroundColor: AppColors.secondary,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.secondary, AppColors.secondaryDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  HeroIcon(
                                    HeroIcons.buildingOffice,
                                    style: HeroIconStyle.outline,
                                    color: Colors.white,
                                    size: 12,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'B2B Listing',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              onPressed: _toggleFavorite,
                              icon: HeroIcon(
                                HeroIcons.heart,
                                style:
                                    _isFavorited
                                        ? HeroIconStyle.solid
                                        : HeroIconStyle.outline,
                                color: _isFavorited ? Colors.red : Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Content
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Business Header
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.1),
                        spreadRadius: 1,
                        blurRadius: 4,
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Business logo
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: AppColors.secondary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.secondary.withOpacity(0.2),
                          ),
                        ),
                        child:
                            businessProfile['logo_url'] != null
                                ? ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: Image.network(
                                    businessProfile['logo_url'],
                                    fit: BoxFit.cover,
                                  ),
                                )
                                : const HeroIcon(
                                  HeroIcons.buildingOffice,
                                  style: HeroIconStyle.outline,
                                  color: AppColors.secondary,
                                  size: 32,
                                ),
                      ),

                      const SizedBox(width: 16),

                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    businessProfile['business_name'] ??
                                        'Business',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                                if (isVerified)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.green,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        HeroIcon(
                                          HeroIcons.checkBadge,
                                          style: HeroIconStyle.solid,
                                          color: Colors.white,
                                          size: 12,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Verified',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              businessProfile['business_type'] ?? 'Business',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey[600],
                              ),
                            ),
                            if (businessProfile['year_established'] != null)
                              Text(
                                'Est. ${businessProfile['year_established']}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey[500],
                                ),
                              ),
                          ],
                        ),
                      ),

                      IconButton(
                        onPressed: () {
                          final businessId = listing['seller_id'];
                          if (businessId != null) {
                            context.push('/business-profile/$businessId');
                          }
                        },
                        icon: const HeroIcon(
                          HeroIcons.arrowTopRightOnSquare,
                          style: HeroIconStyle.outline,
                          color: AppColors.secondary,
                        ),
                        tooltip: 'View Business Profile',
                      ),
                    ],
                  ),
                ),

                // Image Gallery
                if (imageUrls.isNotEmpty)
                  SizedBox(
                    height: 300,
                    child: PageView.builder(
                      itemCount: imageUrls.length,
                      itemBuilder: (context, index) {
                        return Container(
                          margin: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            image: DecorationImage(
                              image: NetworkImage(imageUrls[index]),
                              fit: BoxFit.cover,
                            ),
                          ),
                        );
                      },
                    ),
                  )
                else
                  Container(
                    height: 200,
                    margin: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey[200],
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          HeroIcon(
                            HeroIcons.photo,
                            style: HeroIconStyle.outline,
                            size: 48,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'No images available',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Service/Product Details
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title and Category
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              listing['title'] ?? 'Business Service',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.secondary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              listing['category'] ?? 'Professional Service',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.secondary,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Price
                      if (listing['price'] != null && listing['price'] > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.green.withOpacity(0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const HeroIcon(
                                HeroIcons.currencyDollar,
                                style: HeroIconStyle.outline,
                                color: Colors.green,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Starting from ${CurrencyFormatter.formatNaira(listing['price'])}',
                                style: const TextStyle(
                                  color: Colors.green,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 24),

                      // Description
                      const Text(
                        'Service Description',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        listing['description'] ?? 'No description available',
                        style: TextStyle(
                          color: Colors.grey[700],
                          fontSize: 13,
                          height: 1.6,
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Location
                      if (listing['location'] != null)
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.grey[50],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const HeroIcon(
                                HeroIcons.mapPin,
                                style: HeroIconStyle.outline,
                                color: AppColors.secondary,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Service Location',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      listing['location'],
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 32),

                      // Action Buttons
                      _buildActionButtons(),

                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    final user = Supabase.instance.client.auth.currentUser;
    final isOwnListing = user?.id == _listing!['seller_id'];

    if (isOwnListing) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.secondary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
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
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'This is your business listing',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.secondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            TextButton(
              onPressed: () => context.push('/edit-listing/${_listing!['id']}'),
              child: const Text('Edit'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Primary action buttons
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _contactBusiness,
                icon: const HeroIcon(
                  HeroIcons.chatBubbleLeftRight,
                  style: HeroIconStyle.outline,
                  color: Colors.white,
                ),
                label: const Text('Contact Business'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _requestQuote,
                icon: const HeroIcon(
                  HeroIcons.documentText,
                  style: HeroIconStyle.outline,
                ),
                label: const Text('Request Quote'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  side: const BorderSide(color: AppColors.secondary),
                  foregroundColor: AppColors.secondary,
                ),
              ),
            ),
          ],
        ),

        if (!_hasBusinessProfile) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.orange[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange[200]!),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.orange[600], size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Business Profile Required',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.orange[800],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Create a business profile to interact with B2B listings and access professional features.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.orange[700],
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => context.push('/kyc/business-details'),
                  child: const Text('Create'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class QuoteRequestSheet extends StatefulWidget {
  final Map<String, dynamic> listing;
  final String currentUserId;

  const QuoteRequestSheet({
    super.key,
    required this.listing,
    required this.currentUserId,
  });

  @override
  State<QuoteRequestSheet> createState() => _QuoteRequestSheetState();
}

class _QuoteRequestSheetState extends State<QuoteRequestSheet> {
  final _formKey = GlobalKey<FormState>();
  final _projectDescriptionController = TextEditingController();
  final _budgetController = TextEditingController();
  final _timelineController = TextEditingController();
  final _contactInfoController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _projectDescriptionController.dispose();
    _budgetController.dispose();
    _timelineController.dispose();
    _contactInfoController.dispose();
    super.dispose();
  }

  Future<void> _submitQuoteRequest() async {
    if (!_formKey.currentState!.validate() || _isSubmitting) return;

    setState(() => _isSubmitting = true);

    try {
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );

      // Create a conversation with the quote request details
      final quoteMessage = '''
Quote Request for: ${widget.listing['title']}

Project Description:
${_projectDescriptionController.text.trim()}

Budget Range: ${_budgetController.text.trim()}
Timeline: ${_timelineController.text.trim()}
Contact Information: ${_contactInfoController.text.trim()}

Please provide a detailed quote for this project.
''';

      await databaseService.createConversation(
        [widget.currentUserId, widget.listing['seller_id']],
        listingId: widget.listing['id'],
        initialMessage: quoteMessage,
      );

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Quote request sent successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send quote request: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.only(top: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    const Text(
                      'Request Quote',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const HeroIcon(
                        HeroIcons.xMark,
                        style: HeroIconStyle.outline,
                      ),
                    ),
                  ],
                ),
              ),

              // Form
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Service info
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const HeroIcon(
                                HeroIcons.briefcase,
                                style: HeroIconStyle.outline,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Requesting quote for: ${widget.listing['title']}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 24),

                        // Project description
                        const Text(
                          'Project Description',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _projectDescriptionController,
                          decoration: const InputDecoration(
                            hintText:
                                'Describe your project requirements in detail...',
                            border: OutlineInputBorder(),
                          ),
                          maxLines: 4,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please describe your project';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 20),

                        // Budget range
                        const Text(
                          'Budget Range',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _budgetController,
                          decoration: const InputDecoration(
                            hintText: 'e.g., ₦50,000 - ₦100,000',
                            border: OutlineInputBorder(),
                            prefixText: '₦',
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please specify your budget range';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 20),

                        // Timeline
                        const Text(
                          'Project Timeline',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _timelineController,
                          decoration: const InputDecoration(
                            hintText: 'e.g., 2-3 weeks, ASAP, Flexible',
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please specify your timeline';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 20),

                        // Contact information
                        const Text(
                          'Preferred Contact Method',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _contactInfoController,
                          decoration: const InputDecoration(
                            hintText: 'Phone, email, or preferred meeting time',
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please provide contact information';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 32),

                        // Submit button
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed:
                                _isSubmitting ? null : _submitQuoteRequest,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.secondary,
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
                                        strokeWidth: 2,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                              Colors.white,
                                            ),
                                      ),
                                    )
                                    : const Text(
                                      'Send Quote Request',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                          ),
                        ),

                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
