import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons/heroicons.dart';
import '../services/database_service.dart';

// Global callback for filter button in app bar
class ListingsScreenController {
  static VoidCallback? onFilterPressed;
}

class ListingsScreen extends StatefulWidget {
  const ListingsScreen({super.key});

  @override
  State<ListingsScreen> createState() => _ListingsScreenState();
}

class _ListingsScreenState extends State<ListingsScreen> {
  String _selectedMainCategory = 'All';
  String _selectedSubCategory = 'All';
  final String _searchQuery = '';
  String _sortBy = 'recent';
  Map<String, dynamic> _activeFilters = {};
  List<Map<String, dynamic>> _listings = [];
  final Map<String, int> _categoryCounts = {};
  final Set<int> _favoritedListings = {};
  bool _isLoading = true;
  bool _isFiltering = false;
  String? _errorMessage;
  bool _hasBusinessProfile = false;

  // Category definitions
  final Map<String, List<String>> _categoryStructure = {
    'Physical Item': [
      'Electronics & Tech',
      'Fashion & Apparel',
      'Home & Garden',
      'Sports & Outdoors',
      'Books & Media',
      'Toys & Games',
      'Health & Beauty',
      'Automotive',
      'Tools & Hardware',
      'Arts & Crafts',
      'Other',
    ],
    'Service': [
      'Technology & IT',
      'Home Services',
      'Professional Services',
      'Creative Services',
      'Tutoring & Education',
      'Health & Wellness',
      'Transportation',
      'Event Services',
      'Pet Services',
      'Beauty Services',
      'Food Services',
      'Construction & Trades',
      'Marketing & Advertising',
      'Writing & Translation',
      'Other Services',
    ],
  };

  @override
  void initState() {
    super.initState();
    ListingsScreenController.onFilterPressed = _showFilterBottomSheet;
    _checkBusinessProfile();
    _loadData();
  }

  Future<void> _checkBusinessProfile() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user != null) {
      try {
        final databaseService = DatabaseService();
        final profile = await databaseService.getProfile(user.id);
        if (mounted) {
          setState(() {
            _hasBusinessProfile = profile?['user_type'] == 'business';
          });
        }
      } catch (e) {
        debugPrint('Error checking business profile: $e');
      }
    }
  }

  @override
  void dispose() {
    ListingsScreenController.onFilterPressed = null;
    super.dispose();
  }

  Future<void> _loadData() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final listings = await _fetchListingsData().timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception(
            'Request timed out. Please check your internet connection.',
          );
        },
      );
      if (mounted) {
        setState(() {
          _listings = listings;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading listings: $e');
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load listings: ${e.toString()}';
          _isLoading = false;
        });
      }
    }
  }

  Future<List<Map<String, dynamic>>> _fetchListingsData() async {
    // Use the database service which already filters out unavailable listings
    final databaseService = DatabaseService();

    try {
      // Pass the category to the database query for server-side filtering
      final listings = await databaseService.getAvailableListings(
        category: _selectedMainCategory != 'All' ? _selectedMainCategory : null,
        searchQuery: _searchQuery.isNotEmpty ? _searchQuery : null,
        sort: _sortBy,
        limit: 100, // Get more listings for better filtering
        offset: 0,
      );

      debugPrint(
        'Found ${listings.length} available listings for category: $_selectedMainCategory',
      );

      // Apply additional local filters
      var filteredListings = _applyFilters(listings);

      // Apply subcategory filter if needed
      if (_selectedSubCategory != 'All' && _selectedMainCategory != 'All') {
        filteredListings =
            filteredListings.where((listing) {
              return listing['subcategory'] == _selectedSubCategory;
            }).toList();
      }

      debugPrint(
        'Final result: ${filteredListings.length} listings after all filters',
      );

      return filteredListings;
    } catch (e) {
      debugPrint('Error fetching listings: $e');
      rethrow;
    }
  }

  List<Map<String, dynamic>> _applyFilters(
    List<Map<String, dynamic>> listings,
  ) {
    var filteredListings = listings;

    // Apply price range filter
    if (_activeFilters['minPrice'] != null ||
        _activeFilters['maxPrice'] != null) {
      final minPrice = (_activeFilters['minPrice'] ?? 0).toDouble();
      final maxPrice =
          (_activeFilters['maxPrice'] ?? double.infinity).toDouble();

      filteredListings =
          filteredListings.where((listing) {
            final price = (listing['price'] as num?)?.toDouble() ?? 0.0;
            return price >= minPrice && price <= maxPrice;
          }).toList();
    }

    // Apply condition filter
    if (_activeFilters['condition'] != null) {
      final condition = _activeFilters['condition'] as String;
      filteredListings =
          filteredListings.where((listing) {
            return listing['condition'] == condition;
          }).toList();
    }

    // Apply featured filter
    if (_activeFilters['featuredOnly'] == true) {
      filteredListings =
          filteredListings.where((listing) {
            return listing['is_featured'] == true;
          }).toList();
    }

    return filteredListings;
  }

  Future<void> _fetchListings() async {
    try {
      setState(() => _isFiltering = true);

      final listingsResult = await _fetchListingsData();

      setState(() {
        _listings = listingsResult;
        _isFiltering = false;
        _errorMessage = null;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load listings: ${e.toString()}';
        _isFiltering = false;
      });
    }
  }

  String _getSortLabel(String sortBy) {
    switch (sortBy) {
      case 'recent':
        return 'Newest First';
      case 'price_asc':
        return 'Price: Low to High';
      case 'price_desc':
        return 'Price: High to Low';
      case 'featured':
        return 'Featured First';
      default:
        return 'Newest First';
    }
  }

  bool _hasActiveFilters() {
    return _selectedMainCategory != 'All' ||
        _selectedSubCategory != 'All' ||
        _activeFilters.isNotEmpty ||
        _sortBy != 'recent';
  }

  String _getActiveFiltersText() {
    List<String> activeFilters = [];

    if (_selectedMainCategory != 'All') {
      activeFilters.add(_selectedMainCategory);
    }

    if (_selectedSubCategory != 'All') {
      activeFilters.add(_selectedSubCategory);
    }

    if (_activeFilters['condition'] != null) {
      activeFilters.add(_activeFilters['condition']);
    }

    if (_activeFilters['featuredOnly'] == true) {
      activeFilters.add('Featured');
    }

    if (_activeFilters['minPrice'] != null ||
        _activeFilters['maxPrice'] != null) {
      final minPrice = _activeFilters['minPrice'] ?? 0;
      final maxPrice = _activeFilters['maxPrice'] ?? 1000000;
      if (minPrice > 0 || maxPrice < 1000000) {
        activeFilters.add('Price Range');
      }
    }

    if (_sortBy != 'recent') {
      activeFilters.add(_getSortLabel(_sortBy));
    }

    if (activeFilters.isEmpty) {
      return 'Filters active';
    }

    return 'Filters: ${activeFilters.join(', ')}';
  }

  void _showFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (context) => _FilterBottomSheet(
            currentSortBy: _sortBy,
            currentFilters: _activeFilters,
            onApply: (sortBy, filters) {
              setState(() {
                _sortBy = sortBy;
                _activeFilters = filters;
              });
              _fetchListings();
            },
            onClear: () {
              setState(() {
                _sortBy = 'recent';
                _activeFilters = {};
                _selectedMainCategory = 'All';
                _selectedSubCategory = 'All';
              });
              _fetchListings();
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Column(
            children: [
              // Category Tabs
              _buildCategoryTabs(),

              // Items count and filter status
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                color: Colors.grey[50],
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: '${_listings.length} items',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey[800],
                                  fontFamily: 'Roboto',
                                ),
                              ),
                              if (_selectedMainCategory != 'All')
                                TextSpan(
                                  text: ' in ',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w400,
                                    color: Colors.grey[600],
                                    fontFamily: 'Roboto',
                                  ),
                                ),
                              if (_selectedMainCategory != 'All')
                                TextSpan(
                                  text: _selectedMainCategory,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.secondary,
                                    fontFamily: 'Roboto',
                                  ),
                                ),
                              if (_selectedSubCategory != 'All')
                                TextSpan(
                                  text: ' > $_selectedSubCategory',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.secondary,
                                    fontFamily: 'Roboto',
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Text(
                          _getSortLabel(_sortBy),
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.grey[600],
                            fontFamily: 'Roboto',
                          ),
                        ),
                      ],
                    ),
                    // Active filters indicator
                    if (_hasActiveFilters())
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        child: Row(
                          children: [
                            Icon(
                              Icons.filter_alt,
                              size: 14,
                              color: AppColors.secondary,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                _getActiveFiltersText(),
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.secondary,
                                  fontWeight: FontWeight.w500,
                                  fontFamily: 'Roboto',
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _activeFilters = {};
                                  _selectedMainCategory = 'All';
                                  _selectedSubCategory = 'All';
                                  _sortBy = 'recent';
                                });
                                _fetchListings();
                              },
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Clear All',
                                style: TextStyle(
                                  fontSize: 9,
                                  color: AppColors.secondary,
                                  fontFamily: 'Roboto',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

              // Error Message
              if (_errorMessage != null)
                Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red[50],
                    border: Border.all(color: Colors.red[200]!),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      HeroIcon(
                        HeroIcons.exclamationCircle,
                        style: HeroIconStyle.outline,
                        color: Colors.red[700],
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(color: Colors.red[700]),
                        ),
                      ),
                      TextButton(
                        onPressed: _loadData,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),

              // Listings Grid
              Expanded(
                child: Stack(
                  children: [
                    _isLoading
                        ? _buildLoadingState()
                        : _listings.isEmpty
                        ? _buildEmptyState()
                        : RefreshIndicator(
                          onRefresh: _loadData,
                          color: AppColors.secondary,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _listings.length,
                            itemBuilder: (context, index) {
                              final listing = _listings[index];
                              return _ListingCard(
                                listing: listing,
                                isFavorited: _favoritedListings.contains(
                                  listing['id'],
                                ),
                                onToggleFavorite:
                                    () => _toggleFavorite(listing['id']),
                              );
                            },
                          ),
                        ),
                    // Loading overlay when filtering
                    if (_isFiltering && !_isLoading)
                      Container(
                        color: Colors.white.withOpacity(0.8),
                        child: const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(
                                color: AppColors.secondary,
                              ),
                              SizedBox(height: 16),
                              Text(
                                'Filtering listings...',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 11,
                                  fontFamily: 'Roboto',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingState() {
    return RefreshIndicator(
      onRefresh: _loadData,
      color: AppColors.secondary,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 4,
        itemBuilder: (context, index) {
          return Container(
            margin: const EdgeInsets.only(bottom: 16),
            child: Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.grey[200]!),
              ),
              child: Container(
                height: 140,
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Container(
                      width: 140,
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            height: 16,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: Colors.grey[200],
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            height: 12,
                            width: 100,
                            decoration: BoxDecoration(
                              color: Colors.grey[200],
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            height: 12,
                            width: 150,
                            decoration: BoxDecoration(
                              color: Colors.grey[200],
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return RefreshIndicator(
      onRefresh: _loadData,
      color: AppColors.secondary,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.6,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                HeroIcon(
                  HeroIcons.magnifyingGlass,
                  style: HeroIconStyle.outline,
                  size: 64,
                  color: Colors.grey[400],
                ),
                const SizedBox(height: 16),
                Text(
                  _selectedMainCategory == 'All' &&
                          _selectedSubCategory == 'All'
                      ? 'No listings found'
                      : 'No listings in ${_selectedMainCategory != 'All' ? _selectedMainCategory : 'selected category'}${_selectedSubCategory != 'All' ? ' > $_selectedSubCategory' : ''}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[700],
                    fontFamily: 'Roboto',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _selectedMainCategory == 'All' &&
                          _selectedSubCategory == 'All'
                      ? 'Pull down to refresh or create the first listing'
                      : 'Try selecting a different category or pull down to refresh',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 11,
                    fontFamily: 'Roboto',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_selectedMainCategory != 'All' ||
                        _selectedSubCategory != 'All')
                      OutlinedButton.icon(
                        onPressed: () async {
                          setState(() {
                            _selectedMainCategory = 'All';
                            _selectedSubCategory = 'All';
                          });
                          await _fetchListings();
                        },
                        icon: const HeroIcon(
                          HeroIcons.viewColumns,
                          style: HeroIconStyle.outline,
                        ),
                        label: const Text('Show All'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                        ),
                      ),
                    if (_selectedMainCategory != 'All' ||
                        _selectedSubCategory != 'All')
                      const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: () => context.go('/create-listing'),
                      icon: const HeroIcon(
                        HeroIcons.plus,
                        style: HeroIconStyle.outline,
                      ),
                      label: const Text('Create Listing'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.secondary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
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

  Future<void> _toggleFavorite(int listingId) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to favorite listings')),
      );
      return;
    }

    final supabase = Supabase.instance.client;

    try {
      final existing =
          await supabase
              .from('favorites')
              .select()
              .eq('user_id', user.id)
              .eq('listing_id', listingId)
              .maybeSingle();

      if (existing != null) {
        await supabase
            .from('favorites')
            .delete()
            .eq('user_id', user.id)
            .eq('listing_id', listingId);
      } else {
        await supabase.from('favorites').insert({
          'user_id': user.id,
          'listing_id': listingId,
        });
      }

      setState(() {
        if (_favoritedListings.contains(listingId)) {
          _favoritedListings.remove(listingId);
        } else {
          _favoritedListings.add(listingId);
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _favoritedListings.contains(listingId)
                ? 'Added to favorites'
                : 'Removed from favorites',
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

  Widget _buildCategoryTabs() {
    return Column(
      children: [
        // Main category tabs
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withValues(alpha: 0.08),
                spreadRadius: 1,
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    // All tab
                    _buildCategoryTab(
                      label: 'All',
                      count: _getCategoryCount('All'),
                      isSelected: _selectedMainCategory == 'All',
                      onTap: () => _onMainCategorySelected('All'),
                    ),
                    // Physical Items tab
                    _buildCategoryTab(
                      label: 'Physical Items',
                      count: _getCategoryCount('Physical Item'),
                      isSelected: _selectedMainCategory == 'Physical Item',
                      onTap: () => _onMainCategorySelected('Physical Item'),
                    ),
                    // Services tab
                    _buildCategoryTab(
                      label: 'Services',
                      count: _getCategoryCount('Service'),
                      isSelected: _selectedMainCategory == 'Service',
                      onTap: () => _onMainCategorySelected('Service'),
                    ),
                    // B2B Listings tab
                    _buildB2BTab(),
                  ],
                ),
              ),
              // Loading indicator
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: _isFiltering ? 3 : 1,
                child:
                    _isFiltering
                        ? const LinearProgressIndicator(
                          backgroundColor: Colors.transparent,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            AppColors.secondary,
                          ),
                        )
                        : Container(color: Colors.grey[200]),
              ),
            ],
          ),
        ),

        // Subcategory tabs (show only when a main category is selected)
        if (_selectedMainCategory != 'All' &&
            _categoryStructure.containsKey(_selectedMainCategory))
          Container(
            decoration: BoxDecoration(
              color: Colors.grey[50],
              border: Border(
                bottom: BorderSide(color: Colors.grey[200]!, width: 1),
              ),
            ),
            child: SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                physics: const BouncingScrollPhysics(),
                children: [
                  // All subcategories tab
                  _buildSubCategoryTab(
                    label: 'All',
                    count: _getCategoryCount(_selectedMainCategory),
                    isSelected: _selectedSubCategory == 'All',
                    onTap: () => _onSubCategorySelected('All'),
                  ),
                  // Individual subcategory tabs
                  ..._categoryStructure[_selectedMainCategory]!.map((
                    subcategory,
                  ) {
                    return _buildSubCategoryTab(
                      label: subcategory,
                      count: _getCategoryCount(
                        '$_selectedMainCategory:$subcategory',
                      ),
                      isSelected: _selectedSubCategory == subcategory,
                      onTap: () => _onSubCategorySelected(subcategory),
                    );
                  }),
                ],
              ),
            ),
          ),
      ],
    );
  }

  int _getCategoryCount(String categoryKey) {
    if (categoryKey == 'All') {
      return _categoryCounts['All'] ?? _listings.length;
    } else if (categoryKey == 'Physical Item' || categoryKey == 'Service') {
      return _categoryCounts[categoryKey] ?? 0;
    } else if (categoryKey.contains(':')) {
      // Subcategory format: "MainCategory:SubCategory"
      return _categoryCounts[categoryKey] ?? 0;
    } else {
      // Legacy category support
      return _categoryCounts[categoryKey] ??
          _listings
              .where((listing) => listing['category'] == categoryKey)
              .length;
    }
  }

  Widget _buildSubCategoryTab({
    required String label,
    required int count,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      margin: const EdgeInsets.only(right: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isFiltering ? null : onTap,
          borderRadius: BorderRadius.circular(20),
          splashColor: AppColors.secondary.withValues(alpha: 0.2),
          highlightColor: AppColors.secondary.withValues(alpha: 0.1),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.secondary : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? AppColors.secondary : Colors.grey[300]!,
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.grey[700],
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    fontFamily: 'Roboto',
                  ),
                ),
                if (count > 0 && !_isFiltering)
                  Container(
                    margin: const EdgeInsets.only(left: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color:
                          isSelected
                              ? Colors.white.withValues(alpha: 0.2)
                              : Colors.grey[200],
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      count.toString(),
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.grey[600],
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Roboto',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _onMainCategorySelected(String categoryName) async {
    if (_selectedMainCategory != categoryName && !_isFiltering) {
      try {
        HapticFeedback.lightImpact();
      } catch (e) {
        // Haptic feedback not available on this platform
      }

      setState(() {
        _selectedMainCategory = categoryName;
        _selectedSubCategory =
            'All'; // Reset subcategory when main category changes
      });

      debugPrint('Main category changed to: $_selectedMainCategory');
      debugPrint('Fetching listings for category: $_selectedMainCategory');
      await _fetchListings();
    }
  }

  void _onSubCategorySelected(String subcategoryName) async {
    if (_selectedSubCategory != subcategoryName && !_isFiltering) {
      try {
        HapticFeedback.lightImpact();
      } catch (e) {
        // Haptic feedback not available on this platform
      }

      setState(() {
        _selectedSubCategory = subcategoryName;
      });

      debugPrint('Subcategory changed to: $_selectedSubCategory');
      debugPrint('Main category: $_selectedMainCategory');
      await _fetchListings();
    }
  }

  Widget _buildCategoryTab({
    required String label,
    required int count,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      margin: const EdgeInsets.only(right: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isFiltering ? null : onTap,
          borderRadius: BorderRadius.circular(25),
          splashColor: AppColors.secondary.withOpacity(0.2),
          highlightColor: AppColors.secondary.withOpacity(0.1),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.secondary : Colors.white,
              borderRadius: BorderRadius.circular(25),
              border: Border.all(
                color: isSelected ? AppColors.secondary : Colors.grey[300]!,
                width: isSelected ? 2 : 1,
              ),
              boxShadow:
                  isSelected
                      ? [
                        BoxShadow(
                          color: AppColors.secondary.withOpacity(0.3),
                          spreadRadius: 1,
                          blurRadius: 6,
                          offset: const Offset(0, 3),
                        ),
                      ]
                      : [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.1),
                          spreadRadius: 1,
                          blurRadius: 2,
                          offset: const Offset(0, 1),
                        ),
                      ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isSelected)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    child: const Icon(
                      Icons.check_circle,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                Text(
                  label,
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.grey[700],
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    letterSpacing: 0.2,
                    fontFamily: 'Roboto',
                  ),
                ),
                if (count > 0 && !_isFiltering)
                  Container(
                    margin: const EdgeInsets.only(left: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color:
                          isSelected
                              ? Colors.white.withOpacity(0.2)
                              : AppColors.secondary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      count.toString(),
                      style: TextStyle(
                        color: isSelected ? Colors.white : AppColors.secondary,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Roboto',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildB2BTab() {
    if (!_hasBusinessProfile) {
      return const SizedBox.shrink(); // Don't show if no business profile
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      margin: const EdgeInsets.only(right: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isFiltering ? null : () => context.go('/b2b'),
          borderRadius: BorderRadius.circular(25),
          splashColor: const Color(0xFFD97706).withOpacity(0.2),
          highlightColor: const Color(0xFFD97706).withOpacity(0.1),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFD97706), Color(0xFFF59E0B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(25),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFD97706).withOpacity(0.3),
                  spreadRadius: 1,
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  margin: const EdgeInsets.only(right: 6),
                  child: const HeroIcon(
                    HeroIcons.buildingOffice,
                    style: HeroIconStyle.outline,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
                const Text(
                  'B2B Listings',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                    fontFamily: 'Roboto',
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'PRO',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Roboto',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ListingCard extends StatelessWidget {
  final Map<String, dynamic> listing;
  final bool isFavorited;
  final VoidCallback onToggleFavorite;

  const _ListingCard({
    required this.listing,
    required this.isFavorited,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    // Get the first image from listing_images or fallback to images array
    String? imageUrl;

    // First try to get from listing_images table (preferred)
    if (listing['listing_images'] != null &&
        listing['listing_images'] is List) {
      final images = listing['listing_images'] as List;
      if (images.isNotEmpty) {
        // Find primary image or use first
        final primaryImage = images.firstWhere(
          (img) => img != null && img['is_primary'] == true,
          orElse: () => images.isNotEmpty ? images.first : null,
        );
        if (primaryImage != null && primaryImage['url'] != null) {
          imageUrl = primaryImage['url'].toString().trim();
        }
      }
    }

    // Fallback to images array if no listing_images found
    if (imageUrl == null || imageUrl.isEmpty) {
      if (listing['images'] != null && listing['images'] is List) {
        final imagesArray = listing['images'] as List;
        if (imagesArray.isNotEmpty && imagesArray.first != null) {
          imageUrl = imagesArray.first.toString().trim();
        }
      }
    }

    // Validate URL format
    if (imageUrl != null && imageUrl.isNotEmpty) {
      if (!imageUrl.startsWith('http://') && !imageUrl.startsWith('https://')) {
        imageUrl = null; // Invalid URL format
      }
    }

    final seller = listing['seller'];
    final sellerName =
        seller != null ? (seller['display_name'] ?? 'Unknown') : 'Unknown';
    final sellerRating =
        seller != null ? (seller['average_rating'] ?? 0.0) : 0.0;
    final isFeatured = listing['is_featured'] == true;
    final tradeStatus = listing['trade_status'] ?? 'available';
    final category = listing['category'];

    return GestureDetector(
      onTap: () => context.push('/listing-details/${listing['id']}'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        child: Card(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey[200]!),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Left side - Image
                Stack(
                  children: [
                    Container(
                      width: 180,
                      height: 200,
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                        ),
                      ),
                      child:
                          imageUrl != null && imageUrl.isNotEmpty
                              ? ClipRRect(
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(12),
                                  bottomLeft: Radius.circular(12),
                                ),
                                child: Image.network(
                                  imageUrl,
                                  width: 140,
                                  fit: BoxFit.cover,
                                  loadingBuilder: (
                                    context,
                                    child,
                                    loadingProgress,
                                  ) {
                                    if (loadingProgress == null) return child;
                                    return Center(
                                      child: CircularProgressIndicator(
                                        value:
                                            loadingProgress
                                                        .expectedTotalBytes !=
                                                    null
                                                ? loadingProgress
                                                        .cumulativeBytesLoaded /
                                                    loadingProgress
                                                        .expectedTotalBytes!
                                                : null,
                                        strokeWidth: 2,
                                        color: AppColors.secondary,
                                      ),
                                    );
                                  },
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      color: Colors.grey[100],
                                      child: const Center(
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            HeroIcon(
                                              HeroIcons.photo,
                                              style: HeroIconStyle.outline,
                                              size: 32,
                                              color: Colors.grey,
                                            ),
                                            SizedBox(height: 4),
                                            Text(
                                              'No image',
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: Colors.grey,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              )
                              : Container(
                                color: Colors.grey[100],
                                child: const Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      HeroIcon(
                                        HeroIcons.photo,
                                        style: HeroIconStyle.outline,
                                        size: 32,
                                        color: Colors.grey,
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        'No image',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                    ),
                    // Condition badge
                    Positioned(
                      bottom: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          listing['condition'] ?? 'Used',
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w500,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // Right side - Details
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Title and Favorite button row
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                listing['title'] ?? 'Untitled',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: Colors.black87,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Favorite button
                            InkWell(
                              onTap: onToggleFavorite,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.grey[50],
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: HeroIcon(
                                  HeroIcons.heart,
                                  style:
                                      isFavorited
                                          ? HeroIconStyle.solid
                                          : HeroIconStyle.outline,
                                  size: 16,
                                  color:
                                      isFavorited
                                          ? Colors.red
                                          : Colors.grey[600],
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 6),

                        // Price
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.secondary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '₦${_formatPrice(listing['price'])}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.secondary,
                              fontFamily: 'Roboto',
                            ),
                          ),
                        ),

                        const SizedBox(height: 8),

                        // Description
                        Text(
                          listing['description'] ?? 'No description',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 10,
                            fontFamily: 'Roboto',
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),

                        const SizedBox(height: 8),

                        // Badges row (Featured, Trade Status, Category)
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (isFeatured)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.secondary,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    HeroIcon(
                                      HeroIcons.star,
                                      style: HeroIconStyle.solid,
                                      size: 10,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 3),
                                    Text(
                                      'Featured',
                                      style: TextStyle(
                                        fontSize: 8,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: _getTradeStatusColor(tradeStatus),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                _getTradeStatusText(tradeStatus),
                                style: const TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            if (category != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.grey[200],
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    HeroIcon(
                                      HeroIcons.tag,
                                      style: HeroIconStyle.outline,
                                      size: 9,
                                      color: Colors.grey[700],
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      category,
                                      style: TextStyle(
                                        fontSize: 8,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey[700],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),

                        const Spacer(),

                        // Seller info and location
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  sellerName,
                                  style: TextStyle(
                                    color: Colors.grey[700],
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const Spacer(),
                                HeroIcon(
                                  HeroIcons.star,
                                  style: HeroIconStyle.solid,
                                  size: 11,
                                  color: Colors.amber[700],
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  sellerRating.toStringAsFixed(1),
                                  style: TextStyle(
                                    color: Colors.grey[700],
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                HeroIcon(
                                  HeroIcons.mapPin,
                                  style: HeroIconStyle.solid,
                                  size: 11,
                                  color: Colors.grey[500],
                                ),
                                const SizedBox(width: 3),
                                Expanded(
                                  child: Text(
                                    listing['location'] ?? 'Unknown',
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 10,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Container(
                                  width: 3,
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: Colors.grey[400],
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _formatTimeAgo(listing['created_at']),
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _formatPrice(dynamic price) {
    if (price == null) return '0';
    if (price is num) {
      return price
          .toStringAsFixed(0)
          .replaceAllMapped(
            RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
            (Match m) => '${m[1]},',
          );
    }
    return price.toString();
  }

  static String _formatTimeAgo(String? createdAt) {
    if (createdAt == null) return 'Unknown';

    try {
      final createdDate = DateTime.parse(createdAt);
      final now = DateTime.now();
      final difference = now.difference(createdDate);

      if (difference.inDays > 0) {
        return '${difference.inDays}d ago';
      } else if (difference.inHours > 0) {
        return '${difference.inHours}h ago';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes}m ago';
      } else {
        return 'Just now';
      }
    } catch (e) {
      return 'Unknown';
    }
  }

  static Color _getTradeStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return AppColors.secondary;
      case 'pending':
        return const Color(0xFFF59E0B);
      case 'accepted':
        return AppColors.secondary;
      case 'available':
        return AppColors.secondary;
      case 'reserved':
        return const Color(0xFF8B5CF6);
      default:
        return Colors.grey;
    }
  }

  static String _getTradeStatusText(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return 'Completed';
      case 'pending':
        return 'Pending';
      case 'accepted':
        return 'Accepted';
      case 'available':
        return 'Available';
      case 'reserved':
        return 'Reserved';
      default:
        return status;
    }
  }
}

// Filter Bottom Sheet
class _FilterBottomSheet extends StatefulWidget {
  final String currentSortBy;
  final Map<String, dynamic> currentFilters;
  final Function(String sortBy, Map<String, dynamic> filters) onApply;
  final VoidCallback onClear;

  const _FilterBottomSheet({
    required this.currentSortBy,
    required this.currentFilters,
    required this.onApply,
    required this.onClear,
  });

  @override
  State<_FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends State<_FilterBottomSheet> {
  late String _selectedSort;
  late Map<String, dynamic> _filters;

  // Filter options
  RangeValues _priceRange = const RangeValues(0, 1000000);
  String? _selectedCondition;
  bool _featuredOnly = false;

  @override
  void initState() {
    super.initState();
    _selectedSort = widget.currentSortBy;
    _filters = Map<String, dynamic>.from(widget.currentFilters);

    // Initialize filter values from current filters
    _priceRange = RangeValues(
      (_filters['minPrice'] ?? 0).toDouble(),
      (_filters['maxPrice'] ?? 1000000).toDouble(),
    );
    _selectedCondition = _filters['condition'];
    _featuredOnly = _filters['featuredOnly'] ?? false;
  }

  void _updateFilters() {
    _filters = {
      'minPrice': _priceRange.start.round(),
      'maxPrice': _priceRange.end.round(),
      'condition': _selectedCondition,
      'featuredOnly': _featuredOnly,
    };
  }

  void _clearAllFilters() {
    setState(() {
      _selectedSort = 'recent';
      _priceRange = const RangeValues(0, 1000000);
      _selectedCondition = null;
      _featuredOnly = false;
      _updateFilters();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.5,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) {
          return Column(
            children: [
              // Handle
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header
              Container(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    const Text(
                      'Filter & Sort',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _clearAllFilters,
                      icon: const HeroIcon(
                        HeroIcons.arrowPath,
                        style: HeroIconStyle.outline,
                        size: 16,
                      ),
                      label: const Text('Clear All'),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),

              // Content
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Sort Section
                      _buildSectionTitle('Sort By'),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildSortChip('Newest First', 'recent'),
                          _buildSortChip('Price: Low to High', 'price_asc'),
                          _buildSortChip('Price: High to Low', 'price_desc'),
                          _buildSortChip('Featured First', 'featured'),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // Price Range Section
                      _buildSectionTitle('Price Range (₦)'),
                      const SizedBox(height: 12),
                      RangeSlider(
                        values: _priceRange,
                        min: 0,
                        max: 1000000,
                        divisions: 100,
                        labels: RangeLabels(
                          '₦${_formatPrice(_priceRange.start)}',
                          '₦${_formatPrice(_priceRange.end)}',
                        ),
                        onChanged: (values) {
                          setState(() {
                            _priceRange = values;
                            _updateFilters();
                          });
                        },
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('₦${_formatPrice(_priceRange.start)}'),
                          Text('₦${_formatPrice(_priceRange.end)}'),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // Condition Section
                      _buildSectionTitle('Condition'),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildConditionChip('Any', null),
                          _buildConditionChip('New', 'New'),
                          _buildConditionChip('Like New', 'Like New'),
                          _buildConditionChip('Good', 'Good'),
                          _buildConditionChip('Fair', 'Fair'),
                          _buildConditionChip('Poor', 'Poor'),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // Featured Toggle
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Featured Items Only',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey[800],
                              ),
                            ),
                          ),
                          Switch(
                            value: _featuredOnly,
                            onChanged: (value) {
                              setState(() {
                                _featuredOnly = value;
                                _updateFilters();
                              });
                            },
                            activeColor: AppColors.secondary,
                          ),
                        ],
                      ),

                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),

              // Action Buttons
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  border: Border(top: BorderSide(color: Colors.grey[200]!)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: () {
                          _updateFilters();
                          widget.onApply(_selectedSort, _filters);
                          Navigator.of(context).pop();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.secondary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Apply Filters',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: Colors.black87,
      ),
    );
  }

  Widget _buildSortChip(String label, String value) {
    final isSelected = _selectedSort == value;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() => _selectedSort = value);
      },
      selectedColor: AppColors.secondary.withOpacity(0.2),
      checkmarkColor: AppColors.secondary,
      labelStyle: TextStyle(
        color: isSelected ? AppColors.secondary : Colors.grey[700],
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
      ),
    );
  }

  Widget _buildConditionChip(String label, String? value) {
    final isSelected = _selectedCondition == value;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _selectedCondition = selected ? value : null;
          _updateFilters();
        });
      },
      selectedColor: AppColors.secondary.withOpacity(0.2),
      checkmarkColor: AppColors.secondary,
      labelStyle: TextStyle(
        color: isSelected ? AppColors.secondary : Colors.grey[700],
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
      ),
    );
  }

  String _formatPrice(double price) {
    if (price >= 1000000) {
      return '${(price / 1000000).toStringAsFixed(1)}M';
    } else if (price >= 1000) {
      return '${(price / 1000).toStringAsFixed(0)}K';
    } else {
      return price.toStringAsFixed(0);
    }
  }
}
