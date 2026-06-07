import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons/heroicons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/database_service.dart';
import '../utils/verification_guard.dart';

class ListingDetailsScreen extends StatefulWidget {
  final String listingId;

  const ListingDetailsScreen({super.key, required this.listingId});

  @override
  State<ListingDetailsScreen> createState() => _ListingDetailsScreenState();
}

class _ListingDetailsScreenState extends State<ListingDetailsScreen> {
  Map<String, dynamic>? _listing;
  bool _isLoading = true;
  bool _isFavorited = false;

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

    try {
      final listing = await databaseService.getListing(
        int.parse(widget.listingId),
      );

      if (listing != null) {
        // Check if listing is available for trading
        final isAvailable = await databaseService.isListingAvailable(
          listing['id'],
        );

        setState(() {
          _listing = listing;
          _listing!['is_trade_available'] = isAvailable;
        });

        // Check if favorited
        final user = Supabase.instance.client.auth.currentUser;
        if (user != null) {
          final favorites = await databaseService.getFavorites(user.id);
          setState(() {
            _isFavorited = favorites.any(
              (fav) => fav['listing_id'] == listing['id'],
            );
          });
        }
      }
    } catch (e) {
      print('Error loading listing details: $e');
    }

    setState(() => _isLoading = false);
  }

  Future<void> _toggleFavorite() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to favorite listings')),
      );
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

  Future<void> _contactSeller() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to contact sellers')),
      );
      return;
    }

    final sellerId = _listing!['seller_id'];
    if (sellerId == user.id) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You cannot contact yourself')),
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
            'Hi! I\'m interested in your "${_listing!['title']}" listing.',
      );

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Conversation started! Check your messages.'),
        ),
      );

      context.push('/messages');
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to start conversation: $e')),
      );
    }
  }

  Future<void> _showTradeProposalDialog() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to propose trades')),
      );
      return;
    }

    final sellerId = _listing!['seller_id'];
    if (sellerId == user.id) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You cannot trade with yourself')),
      );
      return;
    }

    final canTrade = await VerificationGuard.ensureAccountVerification(
      context,
      action: 'make a swap',
    );
    if (!canTrade) return;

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
            child: TradeProposalSheet(
              targetListing: _listing!,
              currentUserId: user.id,
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_listing == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'Listing not found',
              style: TextStyle(fontSize: 18, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => context.go('/listings'),
              child: const Text('Back to Listings'),
            ),
          ],
        ),
      );
    }

    final listing = _listing!;
    final seller = listing['seller'];
    final sellerName =
        seller != null ? (seller['display_name'] ?? 'Unknown') : 'Unknown';
    final sellerRating =
        seller != null ? (seller['average_rating'] ?? 0.0) : 0.0;
    final isFeatured = listing['is_featured'] == true;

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
    if (imageUrls.isEmpty &&
        listing['images'] != null &&
        listing['images'] is List) {
      imageUrls = List<String>.from(listing['images']);
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with back button
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => context.go('/listings'),
                  icon: const Icon(Icons.arrow_back),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _toggleFavorite,
                  icon: HeroIcon(
                    HeroIcons.heart,
                    style:
                        _isFavorited
                            ? HeroIconStyle.solid
                            : HeroIconStyle.outline,
                    color: _isFavorited ? Colors.red : Colors.grey,
                  ),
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
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      image: DecorationImage(
                        image: NetworkImage(imageUrls[index]),
                        fit: BoxFit.cover,
                      ),
                    ),
                    child: Stack(
                      children: [
                        if (isFeatured)
                          Positioned(
                            top: 16,
                            left: 16,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.secondary,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  HeroIcon(
                                    HeroIcons.star,
                                    style: HeroIconStyle.solid,
                                    size: 12,
                                    color: Colors.white,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Featured',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        Positioned(
                          bottom: 16,
                          right: 16,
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
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                        ),
                      ],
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
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: HeroIcon(
                  HeroIcons.photo,
                  style: HeroIconStyle.outline,
                  size: 48,
                  color: Colors.grey,
                ),
              ),
            ),

          // Listing Info
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title and Price
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        listing['title'] ?? 'Untitled',
                        style: const TextStyle(
                          fontSize: 16,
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
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '₦${_formatPrice(listing['price'])}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // Category
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    listing['category'] ?? '',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Description
                const Text(
                  'Description',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  listing['description'] ?? 'No description available',
                  style: TextStyle(
                    color: Colors.grey[700],
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 24),

                // Seller Info
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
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
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: Colors.grey[300],
                        backgroundImage:
                            seller['avatar_url'] != null
                                ? NetworkImage(seller['avatar_url'])
                                : null,
                        child:
                            seller['avatar_url'] == null
                                ? Text(
                                  sellerName.substring(0, 1).toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontWeight: FontWeight.bold,
                                  ),
                                )
                                : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sellerName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                                color: Colors.black,
                              ),
                            ),
                            Row(
                              children: [
                                const HeroIcon(
                                  HeroIcons.star,
                                  style: HeroIconStyle.solid,
                                  size: 12,
                                  color: Colors.amber,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  sellerRating.toStringAsFixed(1),
                                  style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          final sellerId = seller['id'];
                          if (sellerId != null) {
                            context.push('/user-profile/$sellerId');
                          }
                        },
                        icon: const Icon(Icons.person),
                        tooltip: 'View Profile',
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Location
                Row(
                  children: [
                    const HeroIcon(
                      HeroIcons.mapPin,
                      style: HeroIconStyle.solid,
                      size: 16,
                      color: Colors.grey,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      listing['location'] ?? 'Unknown location',
                      style: const TextStyle(color: Colors.grey, fontSize: 14),
                    ),
                  ],
                ),

                const SizedBox(height: 32),

                // Action Buttons
                if (listing['is_trade_available'] == false) ...[
                  // Show unavailable notice
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.orange[50],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.orange[200]!),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Colors.orange[600],
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Item Not Available for Trade',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange[800],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'This item is currently involved in an accepted or completed trade.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.orange[700],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Only show contact button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _contactSeller,
                      icon: const HeroIcon(
                        HeroIcons.chatBubbleLeft,
                        style: HeroIconStyle.outline,
                      ),
                      label: const Text('Contact Trader'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.secondary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ] else ...[
                  // Show normal action buttons
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _contactSeller,
                          icon: const HeroIcon(
                            HeroIcons.chatBubbleLeft,
                            style: HeroIconStyle.outline,
                          ),
                          label: const Text('Contact Trader'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.secondary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _showTradeProposalDialog,
                          icon: const HeroIcon(
                            HeroIcons.arrowPath,
                            style: HeroIconStyle.outline,
                          ),
                          label: const Text('Propose Trade'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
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
}

class TradeProposalSheet extends StatefulWidget {
  final Map<String, dynamic> targetListing;
  final String currentUserId;

  const TradeProposalSheet({
    super.key,
    required this.targetListing,
    required this.currentUserId,
  });

  @override
  State<TradeProposalSheet> createState() => _TradeProposalSheetState();
}

class _TradeProposalSheetState extends State<TradeProposalSheet> {
  String _tradeType =
      'listing'; // 'listing', 'time_banking', 'trade_coin', 'service_coin'
  List<Map<String, dynamic>> _userListings = [];
  List<int> _selectedListingIds = [];
  List<Map<String, dynamic>> _selectedListings = [];
  int? _timeBankingHours;
  int? _tradeCoinAmount;
  String _tradeCoinType = 'STC'; // 'STC', 'DTC', 'GTC'
  Map<String, dynamic>? _userTradeCoinBalance;
  int? _serviceCoinAmount;
  String _serviceCoinType = 'BSC'; // 'BSC', 'SSC', 'GSC'
  Map<String, dynamic>? _userServiceCoinBalance;
  bool _isLoading = true;
  bool _isSubmitting = false;

  // Form controllers
  final _meetingLocationController = TextEditingController();
  final _notesController = TextEditingController();
  final _timeBankingController = TextEditingController();
  final _tradeCoinController = TextEditingController();
  final _serviceCoinController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadUserListings();
    _loadTradeCoinBalance();
    _loadServiceCoinBalance();
  }

  @override
  void dispose() {
    _meetingLocationController.dispose();
    _notesController.dispose();
    _timeBankingController.dispose();
    _tradeCoinController.dispose();
    _serviceCoinController.dispose();
    super.dispose();
  }

  Future<void> _loadUserListings() async {
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    try {
      final listings = await databaseService.getUserListings(
        widget.currentUserId,
      );
      // Filter out the target listing and only show available listings
      final availableListings =
          listings
              .where(
                (listing) =>
                    listing['id'] != widget.targetListing['id'] &&
                    listing['is_available'] == true,
              )
              .toList();

      setState(() {
        _userListings = availableListings;
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading user listings: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadTradeCoinBalance() async {
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    try {
      final balance = await databaseService.getUserTradeCoinBalance(
        widget.currentUserId,
      );
      setState(() {
        _userTradeCoinBalance = balance;
      });
    } catch (e) {
      print('Error loading trade coin balance: $e');
    }
  }

  Future<void> _loadServiceCoinBalance() async {
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );
    try {
      final balance = await databaseService.getUserServiceCoinBalance(
        widget.currentUserId,
      );
      setState(() {
        _userServiceCoinBalance = balance;
      });
    } catch (e) {
      print('Error loading service coin balance: $e');
    }
  }

  Future<void> _submitTradeProposal() async {
    if (_isSubmitting) return;

    // Validation
    if (_tradeType == 'listing' && _selectedListingIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least one item to trade'),
        ),
      );
      return;
    }

    if (_tradeType == 'time_banking' &&
        (_timeBankingHours == null || _timeBankingHours! <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter valid time banking hours')),
      );
      return;
    }

    if (_tradeType == 'trade_coin' &&
        (_tradeCoinAmount == null || _tradeCoinAmount! <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid Trade Coin amount')),
      );
      return;
    }

    if (_tradeType == 'service_coin' &&
        (_serviceCoinAmount == null || _serviceCoinAmount! <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid Service Coin amount'),
        ),
      );
      return;
    }

    // Validate Trade Coin balance
    if (_tradeType == 'trade_coin') {
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );
      final hasBalance = await databaseService.validateTradeCoinBalance(
        widget.currentUserId,
        _tradeCoinType,
        _tradeCoinAmount!,
      );

      if (!hasBalance) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Insufficient $_tradeCoinType balance')),
          );
        }
        return;
      }
    }

    // Validate Service Coin balance
    if (_tradeType == 'service_coin') {
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );
      final hasBalance = await databaseService.validateServiceCoinBalance(
        widget.currentUserId,
        _serviceCoinType,
        _serviceCoinAmount!,
      );

      if (!hasBalance) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Insufficient $_serviceCoinType balance')),
          );
        }
        return;
      }
    }

    if (_meetingLocationController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a meeting location')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );

      // Prepare trade data
      final proposerItems = _prepareProposerItems();
      final tradeData = {
        'proposer_id': widget.currentUserId,
        'receiver_id': widget.targetListing['seller_id'],
        'message':
            _notesController.text.trim().isNotEmpty
                ? _notesController.text.trim()
                : 'Trade proposal for "${widget.targetListing['title']}"',
        'meeting_location': _meetingLocationController.text.trim(),
        'proposer_items': proposerItems,
        'status': 'pending',
      };

      print('Submitting trade data: $tradeData'); // Debug log
      print('Proposer items: $proposerItems'); // Debug log

      // Use appropriate create method based on trade type
      final trade =
          _tradeType == 'trade_coin'
              ? await databaseService.createTradeWithCoins(tradeData)
              : _tradeType == 'service_coin'
              ? await databaseService.createTradeWithServiceCoins(tradeData)
              : await databaseService.createTrade(tradeData);

      // Create notification for the seller
      final profile = await databaseService.getProfile(widget.currentUserId);
      final senderName = profile?['display_name'] ?? 'Unknown User';

      await databaseService.createTradeRequestNotification(
        recipientId: widget.targetListing['seller_id'],
        senderName: senderName,
        listingTitle: widget.targetListing['title'],
        tradeId: trade['id'].toString(),
      );

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Trade proposal sent successfully!')),
        );
      }
    } catch (e) {
      print('Error creating trade proposal: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send trade proposal: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  List<Map<String, dynamic>> _prepareProposerItems() {
    final items = <Map<String, dynamic>>[];

    if (_tradeType == 'listing') {
      for (final listingId in _selectedListingIds) {
        final listing = _userListings.firstWhere((l) => l['id'] == listingId);
        items.add({
          'listing_id': listingId,
          'title': listing['title'],
          'description': listing['description'],
          'category': listing['category'],
          'condition': listing['condition'],
          'estimated_value': listing['price'],
        });
      }
    } else if (_tradeType == 'time_banking') {
      items.add({
        'type': 'time_banking',
        'hours': _timeBankingHours,
        'title': 'Time Banking ($_timeBankingHours hours)',
        'description': 'Time banking credit',
      });
    } else if (_tradeType == 'trade_coin') {
      items.add({
        'type': 'trade_coin',
        'coin_type': _tradeCoinType,
        'amount': _tradeCoinAmount,
        'title': '$_tradeCoinType Trade Coins ($_tradeCoinAmount TC)',
        'description': 'Trade Coin payment',
      });
    } else if (_tradeType == 'service_coin') {
      items.add({
        'type': 'service_coin',
        'coin_type': _serviceCoinType,
        'amount': _serviceCoinAmount,
        'title': '$_serviceCoinType Service Coins ($_serviceCoinAmount SC)',
        'description': 'Service Coin payment',
      });
    }

    return items;
  }

  bool get _isTargetItem => widget.targetListing['type'] != 'service';

  @override
  Widget build(BuildContext context) {
    final isItem = _isTargetItem;
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;

    return DraggableScrollableSheet(
      initialChildSize: keyboardHeight > 0 ? 0.95 : 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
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
                      'Propose Trade',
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

              // Scrollable content
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: EdgeInsets.only(
                    left: 20,
                    right: 20,
                    bottom:
                        keyboardHeight > 0
                            ? 20
                            : MediaQuery.of(context).padding.bottom + 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Target item info
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const HeroIcon(
                              HeroIcons.shoppingBag,
                              style: HeroIconStyle.outline,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Trading for: ${widget.targetListing['title']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Trade type selection
                      const Text(
                        'What are you offering?',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Trade options
                      if (isItem) ...[
                        // For items: listings or Trade Coins only
                        _TradeOptionTile(
                          title: 'Your Listed Items',
                          subtitle: 'Select from your available listings',
                          icon: HeroIcons.shoppingBag,
                          isSelected: _tradeType == 'listing',
                          onTap: () => setState(() => _tradeType = 'listing'),
                        ),
                        _TradeOptionTile(
                          title: 'Trade Coins',
                          subtitle: 'Pay with Trade Coin balance',
                          icon: HeroIcons.currencyDollar,
                          isSelected: _tradeType == 'trade_coin',
                          onTap:
                              () => setState(() => _tradeType = 'trade_coin'),
                        ),
                      ] else ...[
                        // For services: listings, time banking, or Service Coins
                        _TradeOptionTile(
                          title: 'Your Listed Services',
                          subtitle: 'Select from your available services',
                          icon: HeroIcons.wrenchScrewdriver,
                          isSelected: _tradeType == 'listing',
                          onTap: () => setState(() => _tradeType = 'listing'),
                        ),
                        _TradeOptionTile(
                          title: 'Service Coins',
                          subtitle: 'Pay with Service Coin balance',
                          icon: HeroIcons.wrenchScrewdriver,
                          isSelected: _tradeType == 'service_coin',
                          onTap:
                              () => setState(() => _tradeType = 'service_coin'),
                        ),
                        _TradeOptionTile(
                          title: 'Time Banking Hours',
                          subtitle: 'Offer time banking credit',
                          icon: HeroIcons.clock,
                          isSelected: _tradeType == 'time_banking',
                          onTap:
                              () => setState(() => _tradeType = 'time_banking'),
                        ),
                      ],

                      const SizedBox(height: 20),

                      // Dynamic content based on trade type
                      _buildTradeTypeContent(),

                      const SizedBox(height: 20),

                      // Meeting location
                      TextFormField(
                        controller: _meetingLocationController,
                        decoration: const InputDecoration(
                          labelText: 'Meeting Location',
                          hintText: 'Where would you like to meet?',
                          border: OutlineInputBorder(),
                        ),
                        onTap: () {
                          // Scroll to make this field visible when keyboard appears
                          Future.delayed(const Duration(milliseconds: 300), () {
                            scrollController.animateTo(
                              scrollController.position.maxScrollExtent * 0.8,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          });
                        },
                      ),

                      const SizedBox(height: 12),

                      // Notes
                      TextFormField(
                        controller: _notesController,
                        decoration: const InputDecoration(
                          labelText: 'Additional Notes (Optional)',
                          hintText: 'Any special requests or conditions...',
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 3,
                        onTap: () {
                          // Scroll to make this field visible when keyboard appears
                          Future.delayed(const Duration(milliseconds: 300), () {
                            scrollController.animateTo(
                              scrollController.position.maxScrollExtent,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          });
                        },
                      ),

                      const SizedBox(height: 20),

                      // Submit button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed:
                              _isSubmitting ? null : _submitTradeProposal,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.secondary,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          child:
                              _isSubmitting
                                  ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white,
                                      ),
                                    ),
                                  )
                                  : const Text(
                                    'Send Trade Proposal',
                                    style: TextStyle(color: Colors.white),
                                  ),
                        ),
                      ),

                      // Extra bottom padding when keyboard is visible
                      if (keyboardHeight > 0) const SizedBox(height: 100),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTradeTypeContent() {
    switch (_tradeType) {
      case 'listing':
        return _buildListingSelection();
      case 'time_banking':
        return _buildTimeBankingSelection();
      case 'trade_coin':
        return _buildTradeCoinSelection();
      case 'service_coin':
        return _buildServiceCoinSelection();
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildListingSelection() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_userListings.isEmpty) {
      return const Center(
        child: Text(
          'You don\'t have any available listings to trade with.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    final bool isService = widget.targetListing['type'] == 'service';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Select items to offer:',
          style: TextStyle(fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 12),

        // Selection button
        InkWell(
          onTap: () async {
            final selected = await Navigator.of(
              context,
            ).push<List<Map<String, dynamic>>>(
              MaterialPageRoute(
                builder:
                    (context) => ItemSelectionScreen(
                      userListings: _userListings,
                      selectedListingIds: _selectedListingIds,
                      isService: isService,
                    ),
              ),
            );

            if (selected != null) {
              setState(() {
                _selectedListings = selected;
                _selectedListingIds =
                    selected.map((l) => l['id'] as int).toList();
              });
            }
          },
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey[300]!),
              borderRadius: BorderRadius.circular(8),
              color: Colors.grey[50],
            ),
            child: Row(
              children: [
                HeroIcon(
                  HeroIcons.squares2x2,
                  style: HeroIconStyle.outline,
                  color: Colors.grey[700],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _selectedListings.isEmpty
                        ? (isService
                            ? 'Tap to select service'
                            : 'Tap to select items')
                        : '${_selectedListings.length} ${isService ? "service" : "item${_selectedListings.length > 1 ? "s" : ""}"} selected',
                    style: TextStyle(
                      color:
                          _selectedListings.isEmpty
                              ? Colors.grey[600]
                              : Colors.black87,
                      fontWeight:
                          _selectedListings.isEmpty
                              ? FontWeight.normal
                              : FontWeight.w500,
                    ),
                  ),
                ),
                HeroIcon(
                  HeroIcons.chevronRight,
                  style: HeroIconStyle.outline,
                  color: Colors.grey[700],
                ),
              ],
            ),
          ),
        ),

        // Display selected items
        if (_selectedListings.isNotEmpty) ...[
          const SizedBox(height: 12),
          ..._selectedListings.map(
            (listing) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(
                  color: AppColors.secondary.withValues(alpha: 0.3),
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  // Image
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: _buildListingImage(listing),
                  ),
                  const SizedBox(width: 12),
                  // Details
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          listing['title'],
                          style: const TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 14,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${listing['category']} • ₦${_formatPrice(listing['price'])}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Remove button
                  IconButton(
                    icon: HeroIcon(
                      HeroIcons.xMark,
                      style: HeroIconStyle.outline,
                      color: Colors.grey[600],
                      size: 20,
                    ),
                    onPressed: () {
                      setState(() {
                        _selectedListings.removeWhere(
                          (l) => l['id'] == listing['id'],
                        );
                        _selectedListingIds.remove(listing['id']);
                      });
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildListingImage(Map<String, dynamic> listing) {
    String? imageUrl;
    if (listing['listing_images'] != null &&
        listing['listing_images'] is List) {
      final images = listing['listing_images'] as List;
      if (images.isNotEmpty) {
        final primaryImage = images.firstWhere(
          (img) => img['is_primary'] == true,
          orElse: () => images.first,
        );
        imageUrl = primaryImage['url'];
      }
    } else if (listing['images'] != null &&
        listing['images'] is List &&
        (listing['images'] as List).isNotEmpty) {
      imageUrl = (listing['images'] as List).first.toString();
    }

    if (imageUrl != null) {
      return Image.network(
        imageUrl,
        width: 60,
        height: 60,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: 60,
            height: 60,
            color: Colors.grey[200],
            child: const Center(
              child: HeroIcon(
                HeroIcons.photo,
                style: HeroIconStyle.outline,
                size: 24,
                color: Colors.grey,
              ),
            ),
          );
        },
      );
    }

    return Container(
      width: 60,
      height: 60,
      color: Colors.grey[200],
      child: const Center(
        child: HeroIcon(
          HeroIcons.photo,
          style: HeroIconStyle.outline,
          size: 24,
          color: Colors.grey,
        ),
      ),
    );
  }

  Widget _buildTradeCoinSelection() {
    final stcBalance = _userTradeCoinBalance?['stc_balance'] ?? 0;
    final dtcBalance = _userTradeCoinBalance?['dtc_balance'] ?? 0;
    final gtcBalance = _userTradeCoinBalance?['gtc_balance'] ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Balance display
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.secondary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.secondary.withOpacity(0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your Trade Coin Balance:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _CoinBalanceChip(
                    label: 'STC',
                    balance: stcBalance,
                    color: Colors.grey,
                  ),
                  _CoinBalanceChip(
                    label: 'DTC',
                    balance: dtcBalance,
                    color: AppColors.secondary,
                  ),
                  _CoinBalanceChip(
                    label: 'GTC',
                    balance: gtcBalance,
                    color: Colors.amber,
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Coin type selection
        const Text(
          'Select coin type:',
          style: TextStyle(fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),

        Row(
          children: [
            Expanded(
              child: _CoinTypeButton(
                label: 'STC',
                fullName: 'Silver',
                isSelected: _tradeCoinType == 'STC',
                color: Colors.grey,
                onTap: () => setState(() => _tradeCoinType = 'STC'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _CoinTypeButton(
                label: 'DTC',
                fullName: 'Diamond',
                isSelected: _tradeCoinType == 'DTC',
                color: AppColors.secondary,
                onTap: () => setState(() => _tradeCoinType = 'DTC'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _CoinTypeButton(
                label: 'GTC',
                fullName: 'Gold',
                isSelected: _tradeCoinType == 'GTC',
                color: Colors.amber,
                onTap: () => setState(() => _tradeCoinType = 'GTC'),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Amount input
        const Text(
          'Enter amount:',
          style: TextStyle(fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _tradeCoinController,
          decoration: InputDecoration(
            labelText: 'Trade Coins',
            hintText: '100',
            border: const OutlineInputBorder(),
            suffixText: 'TC',
            helperText:
                'Available: ${_tradeCoinType == "STC"
                    ? stcBalance
                    : _tradeCoinType == "DTC"
                    ? dtcBalance
                    : gtcBalance} TC',
          ),
          keyboardType: TextInputType.number,
          onChanged: (value) => _tradeCoinAmount = int.tryParse(value),
          onTap: () {
            Future.delayed(const Duration(milliseconds: 300), () {
              if (mounted) {
                final scrollController = PrimaryScrollController.of(context);
                scrollController.animateTo(
                  scrollController.position.maxScrollExtent * 0.7,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                );
              }
            });
          },
        ),
      ],
    );
  }

  Widget _buildTimeBankingSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Enter time banking hours:',
          style: TextStyle(fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _timeBankingController,
          decoration: const InputDecoration(
            labelText: 'Hours',
            hintText: '2',
            border: OutlineInputBorder(),
            suffixText: 'hours',
          ),
          keyboardType: TextInputType.number,
          onChanged: (value) => _timeBankingHours = int.tryParse(value),
          onTap: () {
            // Scroll to make this field visible when keyboard appears
            Future.delayed(const Duration(milliseconds: 300), () {
              if (mounted) {
                // Find the scroll controller from the parent widget
                final scrollController = PrimaryScrollController.of(context);
                scrollController.animateTo(
                  scrollController.position.maxScrollExtent * 0.7,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                );
              }
            });
          },
        ),
      ],
    );
  }

  Widget _buildServiceCoinSelection() {
    final bscBalance = _userServiceCoinBalance?['bsc_balance'] ?? 0;
    final sscBalance = _userServiceCoinBalance?['ssc_balance'] ?? 0;
    final gscBalance = _userServiceCoinBalance?['gsc_balance'] ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Balance display
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.secondary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.secondary.withOpacity(0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your Service Coin Balance:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _CoinBalanceChip(
                    label: 'BSC',
                    balance: bscBalance,
                    color: Colors.brown,
                  ),
                  _CoinBalanceChip(
                    label: 'SSC',
                    balance: sscBalance,
                    color: Colors.grey,
                  ),
                  _CoinBalanceChip(
                    label: 'GSC',
                    balance: gscBalance,
                    color: Colors.amber,
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Coin type selection
        const Text(
          'Select coin type:',
          style: TextStyle(fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),

        Row(
          children: [
            Expanded(
              child: _CoinTypeButton(
                label: 'BSC',
                fullName: 'Bronze',
                isSelected: _serviceCoinType == 'BSC',
                color: Colors.brown,
                onTap: () => setState(() => _serviceCoinType = 'BSC'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _CoinTypeButton(
                label: 'SSC',
                fullName: 'Silver',
                isSelected: _serviceCoinType == 'SSC',
                color: Colors.grey,
                onTap: () => setState(() => _serviceCoinType = 'SSC'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _CoinTypeButton(
                label: 'GSC',
                fullName: 'Gold',
                isSelected: _serviceCoinType == 'GSC',
                color: Colors.amber,
                onTap: () => setState(() => _serviceCoinType = 'GSC'),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Amount input
        const Text(
          'Enter amount:',
          style: TextStyle(fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _serviceCoinController,
          decoration: InputDecoration(
            labelText: 'Service Coins',
            hintText: '100',
            border: const OutlineInputBorder(),
            suffixText: 'SC',
            helperText:
                'Available: ${_serviceCoinType == "BSC"
                    ? bscBalance
                    : _serviceCoinType == "SSC"
                    ? sscBalance
                    : gscBalance} SC',
          ),
          keyboardType: TextInputType.number,
          onChanged: (value) => _serviceCoinAmount = int.tryParse(value),
        ),
      ],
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
}

class _TradeOptionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final HeroIcons icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _TradeOptionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(
            color: isSelected ? AppColors.secondary : Colors.grey[300]!,
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(8),
          color:
              isSelected ? AppColors.secondary.withOpacity(0.1) : Colors.white,
        ),
        child: Row(
          children: [
            HeroIcon(
              icon,
              style: HeroIconStyle.outline,
              color: isSelected ? AppColors.secondary : Colors.grey[600],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: isSelected ? AppColors.secondary : Colors.black,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color:
                          isSelected ? AppColors.secondary : Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const HeroIcon(
                HeroIcons.checkCircle,
                style: HeroIconStyle.solid,
                color: AppColors.secondary,
              ),
          ],
        ),
      ),
    );
  }
}

// Item Selection Screen
class ItemSelectionScreen extends StatefulWidget {
  final List<Map<String, dynamic>> userListings;
  final List<int> selectedListingIds;
  final bool isService;

  const ItemSelectionScreen({
    super.key,
    required this.userListings,
    required this.selectedListingIds,
    required this.isService,
  });

  @override
  State<ItemSelectionScreen> createState() => _ItemSelectionScreenState();
}

class _ItemSelectionScreenState extends State<ItemSelectionScreen> {
  late List<int> _selectedIds;

  @override
  void initState() {
    super.initState();
    _selectedIds = List.from(widget.selectedListingIds);
  }

  void _toggleSelection(int listingId) {
    setState(() {
      if (widget.isService) {
        // Single selection for services
        if (_selectedIds.contains(listingId)) {
          _selectedIds.remove(listingId);
        } else {
          _selectedIds.clear();
          _selectedIds.add(listingId);
        }
      } else {
        // Multiple selection for items
        if (_selectedIds.contains(listingId)) {
          _selectedIds.remove(listingId);
        } else {
          _selectedIds.add(listingId);
        }
      }
    });
  }

  void _confirmSelection() {
    final selectedListings =
        widget.userListings
            .where((listing) => _selectedIds.contains(listing['id']))
            .toList();
    Navigator.of(context).pop(selectedListings);
  }

  String? _getListingImageUrl(Map<String, dynamic> listing) {
    if (listing['listing_images'] != null &&
        listing['listing_images'] is List) {
      final images = listing['listing_images'] as List;
      if (images.isNotEmpty) {
        final primaryImage = images.firstWhere(
          (img) => img['is_primary'] == true,
          orElse: () => images.first,
        );
        return primaryImage['url'];
      }
    } else if (listing['images'] != null &&
        listing['images'] is List &&
        (listing['images'] as List).isNotEmpty) {
      return (listing['images'] as List).first.toString();
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isService ? 'Select Service' : 'Select Items'),
        actions: [
          TextButton(
            onPressed: _selectedIds.isEmpty ? null : _confirmSelection,
            child: Text(
              'Done',
              style: TextStyle(
                color: _selectedIds.isEmpty ? Colors.grey : AppColors.secondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Info banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            color: AppColors.secondary.withValues(alpha: 0.1),
            child: Row(
              children: [
                HeroIcon(
                  HeroIcons.informationCircle,
                  style: HeroIconStyle.outline,
                  color: AppColors.secondary,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.isService
                        ? 'Select one service to offer'
                        : 'Select one or more items to offer',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.secondary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Selection count
          if (_selectedIds.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Colors.grey[50],
              child: Text(
                '${_selectedIds.length} ${widget.isService ? "service" : "item${_selectedIds.length > 1 ? "s" : ""}"} selected',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[700],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),

          // List of items/services
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: widget.userListings.length,
              itemBuilder: (context, index) {
                final listing = widget.userListings[index];
                final listingId = listing['id'] as int;
                final isSelected = _selectedIds.contains(listingId);
                final imageUrl = _getListingImageUrl(listing);

                return GestureDetector(
                  onTap: () => _toggleSelection(listingId),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(
                        color:
                            isSelected
                                ? AppColors.secondary
                                : Colors.grey[300]!,
                        width: isSelected ? 2 : 1,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow:
                          isSelected
                              ? [
                                BoxShadow(
                                  color: AppColors.secondary.withValues(
                                    alpha: 0.2,
                                  ),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                              : null,
                    ),
                    child: Row(
                      children: [
                        // Image
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child:
                              imageUrl != null
                                  ? Image.network(
                                    imageUrl,
                                    width: 80,
                                    height: 80,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return _buildPlaceholderImage();
                                    },
                                  )
                                  : _buildPlaceholderImage(),
                        ),
                        const SizedBox(width: 12),

                        // Details
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                listing['title'],
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                listing['category'] ?? '',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey[600],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.grey[100],
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '₦${_formatPrice(listing['price'])}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Selection indicator
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color:
                                  isSelected
                                      ? AppColors.secondary
                                      : Colors.grey[400]!,
                              width: 2,
                            ),
                            color:
                                isSelected
                                    ? AppColors.secondary
                                    : Colors.transparent,
                          ),
                          child:
                              isSelected
                                  ? const Icon(
                                    Icons.check,
                                    size: 16,
                                    color: Colors.white,
                                  )
                                  : null,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Confirm button at bottom
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _selectedIds.isEmpty ? null : _confirmSelection,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  disabledBackgroundColor: Colors.grey[300],
                ),
                child: Text(
                  _selectedIds.isEmpty
                      ? (widget.isService ? 'Select a service' : 'Select items')
                      : 'Confirm Selection (${_selectedIds.length})',
                  style: TextStyle(
                    color:
                        _selectedIds.isEmpty ? Colors.grey[600] : Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceholderImage() {
    return Container(
      width: 80,
      height: 80,
      color: Colors.grey[200],
      child: const Center(
        child: HeroIcon(
          HeroIcons.photo,
          style: HeroIconStyle.outline,
          size: 32,
          color: Colors.grey,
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
}

// Helper widgets for Trade Coin selection
class _CoinBalanceChip extends StatelessWidget {
  final String label;
  final int balance;
  final Color color;

  const _CoinBalanceChip({
    required this.label,
    required this.balance,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: color.withOpacity(0.8),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            balance.toString(),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _CoinTypeButton extends StatelessWidget {
  final String label;
  final String fullName;
  final bool isSelected;
  final Color color;
  final VoidCallback onTap;

  const _CoinTypeButton({
    required this.label,
    required this.fullName,
    required this.isSelected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Colors.grey[50],
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color : Colors.grey[300]!,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: isSelected ? color : Colors.grey[600],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              fullName,
              style: TextStyle(
                fontSize: 10,
                color: isSelected ? color.withOpacity(0.8) : Colors.grey[500],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
