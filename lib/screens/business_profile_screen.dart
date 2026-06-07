import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons/heroicons.dart';
import '../services/database_service.dart';
import '../constants/app_colors.dart';

class BusinessProfileScreen extends StatefulWidget {
  final String businessId;

  const BusinessProfileScreen({super.key, required this.businessId});

  @override
  State<BusinessProfileScreen> createState() => _BusinessProfileScreenState();
}

class _BusinessProfileScreenState extends State<BusinessProfileScreen> {
  Map<String, dynamic>? _businessProfile;
  List<Map<String, dynamic>> _businessListings = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadBusinessProfile();
  }

  Future<void> _loadBusinessProfile() async {
    try {
      final databaseService = DatabaseService();

      // Load business profile and their listings
      final results = await Future.wait([
        databaseService.getBusinessProfile(widget.businessId),
        databaseService.getBusinessListings(widget.businessId),
      ]);

      setState(() {
        _businessProfile = results[0] as Map<String, dynamic>?;
        _businessListings = List<Map<String, dynamic>>.from(results[1] as List);
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading business profile: $e');
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_businessProfile == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Business Profile')),
        body: const Center(child: Text('Business profile not found')),
      );
    }

    final isVerified = _businessProfile!['verification_status'] == 'verified';
    final businessName = _businessProfile!['business_name'] ?? 'Business';
    final businessTypeRaw = _businessProfile!['business_type'] ?? '';
    final businessTypeLabels = {
      'individual': 'Individual/Freelancer',
      'small_business': 'Small Business',
      'enterprise': 'Enterprise',
    };
    final businessType = businessTypeLabels[businessTypeRaw] ?? businessTypeRaw;
    final description = _businessProfile!['business_description'] ?? '';
    final locationData = _businessProfile!['location'];
    final location =
        locationData is Map
            ? locationData['address'] ?? 'Unknown'
            : locationData?.toString() ?? 'Unknown';
    final website = _businessProfile!['website'];
    final email = _businessProfile!['business_email'];
    final yearEstablished = _businessProfile!['year_established'];

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // App Bar with Banner
          SliverAppBar(
            expandedHeight: 160,
            pinned: true,
            backgroundColor: AppColors.secondary,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  _businessProfile!['banner_url'] != null
                      ? Image.network(
                        _businessProfile!['banner_url'],
                        fit: BoxFit.cover,
                      )
                      : Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.secondary,
                              AppColors.secondaryDark,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: const Center(
                          child: HeroIcon(
                            HeroIcons.buildingOffice,
                            style: HeroIconStyle.outline,
                            color: Colors.white,
                            size: 48,
                          ),
                        ),
                      ),
                  // Gradient overlay to ensure text readability
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.black.withOpacity(0.3),
                          Colors.transparent,
                        ],
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Profile Content
          SliverToBoxAdapter(
            child: Column(
              children: [
                // Business Info Header - Improved spacing
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          // Business Logo - Improved positioning
                          Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.secondary.withOpacity(0.2),
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.1),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child:
                                _businessProfile!['logo_url'] != null
                                    ? ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: Image.network(
                                        _businessProfile!['logo_url'],
                                        fit: BoxFit.cover,
                                        errorBuilder: (
                                          context,
                                          error,
                                          stackTrace,
                                        ) {
                                          return Container(
                                            decoration: BoxDecoration(
                                              color: AppColors.secondary
                                                  .withOpacity(0.1),
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                            child: const HeroIcon(
                                              HeroIcons.buildingOffice,
                                              style: HeroIconStyle.outline,
                                              color: AppColors.secondary,
                                              size: 40,
                                            ),
                                          );
                                        },
                                      ),
                                    )
                                    : Container(
                                      decoration: BoxDecoration(
                                        color: AppColors.secondary.withOpacity(
                                          0.1,
                                        ),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: const HeroIcon(
                                        HeroIcons.buildingOffice,
                                        style: HeroIconStyle.outline,
                                        color: AppColors.secondary,
                                        size: 40,
                                      ),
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
                                        businessName,
                                        style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ),
                                    if (isVerified)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.green,
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            HeroIcon(
                                              HeroIcons.checkBadge,
                                              style: HeroIconStyle.solid,
                                              color: Colors.white,
                                              size: 16,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              'Verified',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),

                                const SizedBox(height: 8),

                                Text(
                                  businessType,
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.grey[600],
                                  ),
                                ),

                                if (yearEstablished != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Established $yearEstablished',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey[500],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // Action Buttons
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                // TODO: Implement contact business
                              },
                              icon: const HeroIcon(
                                HeroIcons.chatBubbleLeft,
                                style: HeroIconStyle.outline,
                                size: 20,
                              ),
                              label: const Text('Contact'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.secondary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(width: 12),

                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                // TODO: Implement view all listings
                              },
                              icon: const HeroIcon(
                                HeroIcons.rectangleStack,
                                style: HeroIconStyle.outline,
                                size: 20,
                              ),
                              label: const Text('View Listings'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.secondary,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Business Details
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'About',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),

                      const SizedBox(height: 16),

                      Text(
                        description,
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey[700],
                          height: 1.5,
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Contact Information
                      const Text(
                        'Contact Information',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),

                      const SizedBox(height: 16),

                      _buildContactItem(HeroIcons.mapPin, 'Location', location),

                      if (email != null)
                        _buildContactItem(HeroIcons.envelope, 'Email', email),

                      if (website != null)
                        _buildContactItem(
                          HeroIcons.globeAlt,
                          'Website',
                          website,
                        ),
                    ],
                  ),
                ),

                // Business Listings
                if (_businessListings.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Services & Products (${_businessListings.length})',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                // TODO: Navigate to all business listings
                              },
                              child: const Text('View All'),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        ...(_businessListings
                            .take(3)
                            .map((listing) => _buildListingItem(listing))),
                      ],
                    ),
                  ),

                const SizedBox(height: 80), // Bottom padding
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactItem(HeroIcons icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          HeroIcon(
            icon,
            style: HeroIconStyle.outline,
            color: AppColors.secondary,
            size: 20,
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                value,
                style: const TextStyle(fontSize: 14, color: Colors.black87),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildListingItem(Map<String, dynamic> listing) {
    final images = listing['listing_images'] as List? ?? [];
    final primaryImage =
        images.isNotEmpty
            ? images.firstWhere(
              (img) => img['is_primary'] == true,
              orElse: () => images.first,
            )
            : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: InkWell(
        onTap: () => context.push('/b2b-listing-details/${listing['id']}'),
        child: Row(
          children: [
            // Image
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: Colors.grey[200],
              ),
              child:
                  primaryImage != null
                      ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          primaryImage['url'],
                          fit: BoxFit.cover,
                        ),
                      )
                      : const HeroIcon(
                        HeroIcons.cube,
                        style: HeroIconStyle.outline,
                        color: Colors.grey,
                        size: 24,
                      ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    listing['title'] ?? 'Service',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),

                  const SizedBox(height: 4),

                  if (listing['description'] != null)
                    Text(
                      listing['description'],
                      style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),

            if (listing['price'] != null && listing['price'] > 0)
              Text(
                '₦${listing['price']}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
