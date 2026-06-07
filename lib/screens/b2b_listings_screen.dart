import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons/heroicons.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/database_service.dart';
import '../utils/currency_formatter.dart';
import '../utils/verification_guard.dart';

class B2BListingsScreen extends StatefulWidget {
  const B2BListingsScreen({super.key});

  @override
  State<B2BListingsScreen> createState() => _B2BListingsScreenState();
}

class _B2BListingsScreenState extends State<B2BListingsScreen> {
  List<Map<String, dynamic>> _listings = [];
  bool _isLoading = true;
  bool _hasBusinessProfile = false;
  String? _userType;

  @override
  void initState() {
    super.initState();
    _checkBusinessProfile();
  }

  Future<void> _checkBusinessProfile() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    if (authProvider.user != null) {
      try {
        final profile = await databaseService.getProfile(authProvider.user!.id);
        final isBusinessVerified =
            await VerificationGuard.hasBusinessVerification(
          userId: authProvider.user!.id,
        );
        setState(() {
          _userType = profile?['user_type'];
          _hasBusinessProfile = _userType == 'business' && isBusinessVerified;
        });

        if (_hasBusinessProfile) {
          await _loadB2BListings();
        }
      } catch (e) {
        print('Error checking business profile: $e');
      }
    }

    setState(() => _isLoading = false);
  }

  Future<void> _loadB2BListings() async {
    try {
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );

      // Get B2B listings (listings from business users)
      final listings = await databaseService.getB2BListings();

      setState(() {
        _listings = listings;
      });
    } catch (e) {
      print('Error loading B2B listings: $e');
    }
  }

  void _showCreateBusinessProfileDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Business Profile Required'),
            content: const Text(
              'To access B2B listings and services, you need a business profile with CAC verification.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  context.push(
                    _userType == 'business'
                        ? '/verification'
                        : '/kyc/business-details',
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  _userType == 'business'
                      ? 'Verify CAC'
                      : 'Create Business Profile',
                ),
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

    if (!_hasBusinessProfile) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('B2B Marketplace'),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.secondary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const HeroIcon(
                    HeroIcons.buildingOffice,
                    style: HeroIconStyle.outline,
                    color: AppColors.secondary,
                    size: 64,
                  ),
                ),

                const SizedBox(height: 24),

                Text(
                  _userType == 'business'
                      ? 'CAC Verification Required'
                      : 'Business Profile Required',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 16),

                Text(
                  _userType == 'business'
                      ? 'Verify your CAC to unlock B2B listings, business swaps, and professional marketplace features.'
                      : 'Access exclusive B2B listings and connect with other businesses. Create your business profile to unlock professional trading opportunities.',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 32),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed:
                        () => context.push(
                          _userType == 'business'
                              ? '/verification'
                              : '/kyc/business-details',
                        ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      _userType == 'business'
                          ? 'Verify CAC'
                          : 'Create Business Profile',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                TextButton(
                  onPressed: () => context.pop(),
                  child: const Text(
                    'Back to P2P Listings',
                    style: TextStyle(color: AppColors.secondary, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: Column(
        children: [
          // B2B Header Info
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.secondary.withOpacity(0.1),
                  AppColors.secondaryDark.withOpacity(0.05),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.secondary.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const HeroIcon(
                    HeroIcons.buildingOffice,
                    style: HeroIconStyle.outline,
                    color: AppColors.secondary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Business-to-Business Marketplace',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Professional services and products for businesses',
                        style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Listings count
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${_listings.length} business listings available',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[800],
                  ),
                ),
                TextButton.icon(
                  onPressed:
                      () => context.push('/create-listing?type=business'),
                  icon: const HeroIcon(
                    HeroIcons.plus,
                    style: HeroIconStyle.outline,
                    size: 16,
                  ),
                  label: const Text('List Service'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.secondary,
                  ),
                ),
              ],
            ),
          ),

          // Listings
          Expanded(
            child:
                _listings.isEmpty
                    ? _buildEmptyState()
                    : RefreshIndicator(
                      onRefresh: _loadB2BListings,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _listings.length,
                        itemBuilder: (context, index) {
                          final listing = _listings[index];
                          return _B2BListingCard(listing: listing);
                        },
                      ),
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(20),
              ),
              child: HeroIcon(
                HeroIcons.buildingStorefront,
                style: HeroIconStyle.outline,
                color: Colors.grey[400],
                size: 64,
              ),
            ),

            const SizedBox(height: 24),

            const Text(
              'No B2B Listings Yet',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),

            const SizedBox(height: 12),

            const Text(
              'Be the first to list your business services or products in the B2B marketplace.',
              style: TextStyle(fontSize: 13, color: Colors.grey, height: 1.5),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 32),

            ElevatedButton.icon(
              onPressed: () => context.push('/create-listing?type=business'),
              icon: const HeroIcon(
                HeroIcons.plus,
                style: HeroIconStyle.outline,
                size: 20,
              ),
              label: const Text('Create B2B Listing'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _B2BListingCard extends StatelessWidget {
  final Map<String, dynamic> listing;

  const _B2BListingCard({required this.listing});

  @override
  Widget build(BuildContext context) {
    final images = listing['listing_images'] as List? ?? [];
    final primaryImage =
        images.isNotEmpty
            ? images.firstWhere(
              (img) => img['is_primary'] == true,
              orElse: () => images.first,
            )
            : null;

    final businessProfile = listing['business_profile'] ?? {};
    final isVerified = businessProfile['verification_status'] == 'verified';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.grey[200]!),
        ),
        child: InkWell(
          onTap: () => context.push('/b2b-listing-details/${listing['id']}'),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Business logo or placeholder
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.secondary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.secondary.withOpacity(0.2),
                        ),
                      ),
                      child:
                          businessProfile['logo_url'] != null
                              ? ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.network(
                                  businessProfile['logo_url'],
                                  fit: BoxFit.cover,
                                ),
                              )
                              : const HeroIcon(
                                HeroIcons.buildingOffice,
                                style: HeroIconStyle.outline,
                                color: AppColors.secondary,
                                size: 24,
                              ),
                    ),

                    const SizedBox(width: 12),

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
                                    fontSize: 12,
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
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Listing content
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Image
                    if (primaryImage != null)
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: Colors.grey[100],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            primaryImage['url'],
                            fit: BoxFit.cover,
                            errorBuilder:
                                (context, error, stackTrace) => Container(
                                  color: Colors.grey[200],
                                  child: const Icon(
                                    Icons.image_not_supported,
                                    color: Colors.grey,
                                    size: 32,
                                  ),
                                ),
                          ),
                        ),
                      ),

                    if (primaryImage != null) const SizedBox(width: 16),

                    // Content
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            listing['title'] ?? 'Business Service',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),

                          const SizedBox(height: 8),

                          if (listing['description'] != null)
                            Text(
                              listing['description'],
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[600],
                                height: 1.4,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),

                          const SizedBox(height: 12),

                          Row(
                            children: [
                              if (listing['price'] != null &&
                                  listing['price'] > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    CurrencyFormatter.formatNaira(
                                      listing['price'],
                                    ),
                                    style: const TextStyle(
                                      color: Colors.green,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),

                              const Spacer(),

                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.secondary.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'B2B',
                                  style: TextStyle(
                                    color: AppColors.secondary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
