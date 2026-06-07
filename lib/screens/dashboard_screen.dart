import 'dart:ui';

import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons/heroicons.dart';
import '../providers/auth_provider.dart';
import '../providers/location_provider.dart';
import '../services/database_service.dart';
import 'offer_help_screen.dart';
import 'time_banking_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic>? _userProfile;
  Map<String, dynamic>? _dashboardStats;
  List<Map<String, dynamic>> _recentTrades = [];
  List<Map<String, dynamic>> _smartMatches = [];
  bool _isLoading = true;
  bool _isLoadingMatches = false;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );
    final locationProvider = Provider.of<LocationProvider>(
      context,
      listen: false,
    );

    if (authProvider.user != null) {
      try {
        final results = await Future.wait([
          databaseService.getProfile(authProvider.user!.id),
          databaseService.getDashboardStats(authProvider.user!.id),
          databaseService.getRecentTrades(authProvider.user!.id),
        ]);

        _userProfile = results[0] as Map<String, dynamic>?;
        _dashboardStats = results[1] as Map<String, dynamic>?;

        // Transform recent trades data to match expected format
        final rawTrades = List<Map<String, dynamic>>.from(results[2] as List);
        _recentTrades =
            rawTrades.map((trade) {
              final isProposer = trade['proposer_id'] == authProvider.user!.id;
              final otherUser =
                  isProposer ? trade['receiver'] : trade['proposer'];
              final status = trade['status'] ?? 'pending';
              final createdAt = DateTime.parse(trade['created_at']);
              final timeAgo = _getTimeAgo(createdAt);

              // Get the first item from proposer_items
              String itemTitle = 'Trade Items';
              final proposerItems = trade['proposer_items'];

              if (proposerItems != null) {
                List<dynamic> items = [];

                // Handle both List and String formats
                if (proposerItems is List) {
                  items = proposerItems;
                } else if (proposerItems is String) {
                  try {
                    // If it's a JSON string, we might need to parse it
                    // For now, just use the string as is
                    itemTitle = 'Trade Proposal';
                  } catch (e) {
                    itemTitle = 'Trade Items';
                  }
                }

                if (items.isNotEmpty) {
                  final firstItem = items.first;
                  if (firstItem is Map<String, dynamic>) {
                    if (firstItem['title'] != null) {
                      itemTitle = firstItem['title'];
                    } else if (firstItem['type'] == 'trade_coin') {
                      itemTitle =
                          '${firstItem['coin_type']} Trade Coins (${firstItem['amount'] ?? 0} TC)';
                    } else if (firstItem['type'] == 'time_banking') {
                      itemTitle = 'Time Banking (${firstItem['hours'] ?? 0}h)';
                    }

                    // If multiple items, show count
                    if (items.length > 1) {
                      itemTitle += ' +${items.length - 1} more';
                    }
                  }
                }
              }

              return {
                'id': trade['id'],
                'with': otherUser?['display_name'] ?? 'Unknown User',
                'item': itemTitle,
                'status': status,
                'date': timeAgo,
              };
            }).toList();

        // Check if user has a location set; handle missing profiles safely
        final locationValue = _userProfile?['location'];
        final hasLocation =
            locationValue is String && locationValue.trim().isNotEmpty;

        if (!hasLocation) {
          // Automatically fetch and update location
          try {
            await locationProvider.fetchCurrentLocation();
            final state = locationProvider.currentState;
            if (state != null &&
                state.isNotEmpty &&
                authProvider.user != null) {
              // Update user profile with detected location (if a row exists)
              await databaseService.updateProfile(authProvider.user!.id, {
                'location': state,
                'location_updated_at': DateTime.now().toIso8601String(),
              });
              // Update local profile data
              _userProfile ??= {};
              _userProfile!['location'] = state;
            }
          } catch (e) {
            print('Error automatically updating location: $e');
          }
        }

        // Load smart matches after basic data is loaded
        _loadSmartMatches();
      } catch (e) {
        print('Error loading dashboard data: $e');
      }
    }

    setState(() => _isLoading = false);
  }

  Future<void> _loadSmartMatches() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    if (authProvider.user == null) return;

    setState(() => _isLoadingMatches = true);

    try {
      final matches = await databaseService.getSmartMatches(
        authProvider.user!.id,
      );
      setState(() {
        _smartMatches = matches;
      });
    } catch (e) {
      print('Error loading smart matches: $e');
    } finally {
      setState(() => _isLoadingMatches = false);
    }
  }

  Future<void> _refreshDashboard() async {
    await _loadDashboardData();
  }

  void _showRequestTimeCreditBottomSheet() {
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder:
          (context) => CreateTimeRequestSheet(
            onRequestCreated: () {
              // Just indicate success, don't navigate - the sheet handles that
            },
          ),
    ).then((result) {
      // Show success message if request was created successfully
      if (result == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Time request created successfully!')),
        );
      }
    });
  }

  Future<List<Map<String, dynamic>>> _fetchAvailableHelpRequests() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    if (authProvider.user == null) {
      return [];
    }

    try {
      final requestsResult = await databaseService.getTimeBankingRequests();

      // Filter out current user's own requests, matching TimeBankingScreen logic
      final filteredRequests =
          requestsResult
              .where(
                (request) => request['requester_id'] != authProvider.user!.id,
              )
              .toList();

      return List<Map<String, dynamic>>.from(filteredRequests);
    } catch (e) {
      print('Error loading available help requests: $e');
      rethrow;
    }
  }

  void _showGiveHelpBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return FutureBuilder<List<Map<String, dynamic>>>(
          future: _fetchAvailableHelpRequests(),
          builder: (context, snapshot) {
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.6,
              minChildSize: 0.4,
              maxChildSize: 0.9,
              builder: (context, scrollController) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Text(
                            'Failed to load available help requests.',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Please try again later.',
                            style: TextStyle(color: Colors.grey),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final requests = snapshot.data ?? [];

                return Container(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Available Help Requests',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (requests.isEmpty)
                        const Expanded(
                          child: Center(
                            child: Text(
                              'No available requests right now.',
                              style: TextStyle(
                                color: Colors.grey,
                                fontFamily: 'Roboto',
                              ),
                            ),
                          ),
                        )
                      else
                        Expanded(
                          child: ListView.builder(
                            controller: scrollController,
                            itemCount: requests.length,
                            itemBuilder: (context, index) {
                              final request = requests[index];
                              return _HelpRequestItem(
                                title: request['title'] ?? 'Time Request',
                                description:
                                    request['description'] ?? 'No description',
                                timeCredit: request['hours_requested'] ?? 0,
                                requester:
                                    request['requester']?['display_name'] ??
                                    request['requester_name'] ??
                                    'Unknown User',
                                onAccept: () async {
                                  final result = await Navigator.of(
                                    context,
                                  ).push(
                                    MaterialPageRoute(
                                      builder:
                                          (context) =>
                                              OfferHelpScreen(request: request),
                                    ),
                                  );

                                  if (result == true && mounted) {
                                    Navigator.of(context).pop();
                                  }
                                },
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  void _showComingSoonDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Coming Soon!'),
            content: const Text(
              'This feature is currently under development. Stay tuned for updates!',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
    );
  }

  String _getTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  String _formatNumber(dynamic value) {
    if (value == null) return '0';
    final numValue = value is int ? value : (value is double ? value.toInt() : int.tryParse(value.toString()) ?? 0);
    return numValue.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final stats = [
      {
        'label': 'Active Listings',
        'value': _formatNumber(_dashboardStats?['active_listings']),
        'icon': HeroIcons.cube,
        'style': HeroIconStyle.outline,
        'color': const Color(0xFF10B981),
        'route': '/my-listings',
      },
      {
        'label': 'Available Listings',
        'value': _formatNumber(_dashboardStats?['total_listings']),
        'icon': HeroIcons.squares2x2,
        'style': HeroIconStyle.outline,
        'color': const Color(0xFF10B981),
        'route': '/listings',
      },
      {
        'label': 'Pending Trades',
        'value': _formatNumber(_dashboardStats?['pending_trades']),
        'icon': HeroIcons.arrowPath,
        'style': HeroIconStyle.outline,
        'color': const Color(0xFF10B981),
        'route': '/trades?tab=0', // Navigate to pending trades tab
      },
      {
        'label': 'Accepted Trades',
        'value': _formatNumber(_dashboardStats?['accepted_trades']),
        'icon': HeroIcons.handThumbUp,
        'style': HeroIconStyle.outline,
        'color': const Color(0xFF10B981),
        'route': '/trades?tab=1', // Navigate to accepted trades tab
      },
      {
        'label': 'Time Balance',
        'value': '${_formatNumber(_dashboardStats?['time_balance'])}h',
        'icon': HeroIcons.clock,
        'style': HeroIconStyle.outline,
        'color': const Color(0xFF10B981),
        'route': '/timebank',
      },
      {
        'label': 'Trade Coin',
        'value': _formatNumber(_dashboardStats?['coin_balance']),
        'icon': HeroIcons.currencyBangladeshi,
        'style': HeroIconStyle.outline,
        'color': const Color(0xFF10B981),
        'route': '/giftcards',
      },
    ];

    return RefreshIndicator(
      onRefresh: _refreshDashboard,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.secondary,
                    AppColors.secondaryDark,
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.secondary.withOpacity(0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'Welcome back!',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            fontFamily: 'Roboto',
                            letterSpacing: -0.5,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Here\'s what\'s happening today',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white70,
                            fontFamily: 'Roboto',
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 56,
                    height: 56,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.22),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.18),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Image.asset(
                      'assets/icons/swopify.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                ],
              ),
            ),

            // Stats Grid
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withOpacity(0.82),
                    AppColors.secondary.withOpacity(0.18),
                    AppColors.primary.withOpacity(0.10),
                  ],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white.withOpacity(0.72)),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.secondary.withOpacity(0.18),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                  BoxShadow(
                    color: Colors.white.withOpacity(0.7),
                    blurRadius: 10,
                    offset: const Offset(-4, -4),
                  ),
                ],
              ),
              child: GridView.count(
                crossAxisCount: 3,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 1.5,
                children: stats.map((stat) => _StatCard(stat: stat)).toList(),
              ),
            ),

            const SizedBox(height: 24),

            // Quick Actions
            _GlassSection(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Quick Actions',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                      fontFamily: 'Roboto',
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 16),
                  GridView.count(
                    crossAxisCount: 4,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 1.0,
                    children: [
                      _QuickActionButton(
                        icon: HeroIcons.cube,
                        style: HeroIconStyle.outline,
                        label: 'Create Listing',
                        onTap: () => context.go('/create-listing'),
                      ),
                      _QuickActionButton(
                        icon: HeroIcons.buildingOffice,
                        style: HeroIconStyle.outline,
                        label: 'B2B Market',
                        onTap: () => context.go('/b2b'),
                      ),
                      _QuickActionButton(
                        icon: HeroIcons.clock,
                        style: HeroIconStyle.outline,
                        label: 'Time Banking',
                        onTap: () => context.go('/timebank'),
                      ),
                      _QuickActionButton(
                        icon: HeroIcons.clock,
                        style: HeroIconStyle.outline,
                        label: 'Request Help',
                        onTap: _showRequestTimeCreditBottomSheet,
                      ),
                      _QuickActionButton(
                        icon: HeroIcons.currencyBangladeshi,
                        style: HeroIconStyle.outline,
                        label: 'Get Trade Coin',
                        onTap: () => context.go('/trade-coin-marketplace'),
                      ),
                      _QuickActionButton(
                        icon: HeroIcons.handRaised,
                        style: HeroIconStyle.outline,
                        label: 'Give Help',
                        onTap: _showGiveHelpBottomSheet,
                      ),
                      _QuickActionButton(
                        icon: HeroIcons.documentText,
                        style: HeroIconStyle.outline,
                        label: 'My Listings',
                        onTap: () => context.go('/my-listings'),
                      ),
                      _QuickActionButton(
                        icon: HeroIcons.shieldCheck,
                        style: HeroIconStyle.outline,
                        label: 'Safe Zone',
                        badge: 'Coming Soon!',
                        onTap: () => context.go('/safezones'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Smart Matches
            _GlassSection(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Smart Matches',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                          fontFamily: 'Roboto',
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (_isLoadingMatches)
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      const Spacer(),
                      if (_smartMatches.isNotEmpty)
                        TextButton(
                          onPressed: () => context.go('/listings'),
                          child: const Text('View All'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Consumer<LocationProvider>(
                    builder: (context, locationProvider, child) {
                      final userState = _userProfile?['state'] as String?;
                      final userLga = _userProfile?['lga'] as String?;
                      final legacyLocation =
                          _userProfile?['location'] as String?;

                      final hasLocation =
                          (userState != null && userState.isNotEmpty) ||
                          (legacyLocation != null && legacyLocation.isNotEmpty);

                      final locationLabel =
                          userState != null && userState.isNotEmpty
                              ? (userLga != null && userLga.isNotEmpty
                                  ? '$userLga, $userState'
                                  : userState)
                              : (legacyLocation ?? '');

                      if (!hasLocation) {
                        return Column(
                          children: [
                            const Icon(
                              Icons.location_off,
                              size: 48,
                              color: Colors.grey,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Set your state and LGA in your profile to see smart matches near you.',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 14,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            ElevatedButton(
                              onPressed: () => context.go('/profile'),
                              child: const Text('Update Profile'),
                            ),
                          ],
                        );
                      }

                      if (_smartMatches.isEmpty && !_isLoadingMatches) {
                        return Column(
                          children: [
                            const Icon(
                              Icons.search_off,
                              size: 48,
                              color: Colors.grey,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'No matches found in $locationLabel yet.',
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 14,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Create a listing or browse available items to get better matches.',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        );
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Based on your location: $locationLabel',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 170,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: _smartMatches.length,
                              itemBuilder: (context, index) {
                                final match = _smartMatches[index];
                                return _SmartMatchCard(
                                  listing: match,
                                  onTap:
                                      () => context.push(
                                        '/listing/${match['id']}',
                                      ),
                                );
                              },
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),

            if (_recentTrades.isNotEmpty) ...[
              const SizedBox(height: 24),

              // Recent Trades
              _GlassSection(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Recent Trades',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ..._recentTrades.map((trade) => _TradeItem(trade: trade)),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 80), // Space for FAB
          ],
        ),
      ),
    );
  }
}

class _GlassSection extends StatelessWidget {
  final Widget child;

  const _GlassSection({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.secondary.withOpacity(0.18),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: Colors.white.withOpacity(0.72),
            blurRadius: 10,
            offset: const Offset(-4, -4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withOpacity(0.72),
                  AppColors.secondary.withOpacity(0.18),
                  Colors.white.withOpacity(0.44),
                ],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withOpacity(0.76)),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final Map<String, dynamic> stat;

  const _StatCard({required this.stat});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          final route = stat['route'] as String?;
          if (route != null) {
            context.push(route);
          }
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: AppColors.secondary.withOpacity(0.22),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
              BoxShadow(
                color: Colors.white.withOpacity(0.75),
                blurRadius: 8,
                offset: const Offset(-3, -3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withOpacity(0.70),
                      AppColors.secondary.withOpacity(0.20),
                      Colors.white.withOpacity(0.42),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withOpacity(0.78)),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.secondary.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.secondary.withOpacity(0.12),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.secondary.withOpacity(0.24),
                                blurRadius: 18,
                                offset: const Offset(0, 7),
                              ),
                              BoxShadow(
                                color: Colors.white.withOpacity(0.75),
                                blurRadius: 8,
                                offset: const Offset(-3, -3),
                              ),
                            ],
                          ),
                          child: HeroIcon(
                            stat['icon'],
                            style: stat['style'],
                            color: AppColors.secondary,
                            size: 22,
                          ),
                        ),
                        Positioned(
                          top: -7,
                          right: -7,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.secondary,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.9),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.secondary.withOpacity(0.35),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 22,
                              minHeight: 18,
                            ),
                            child: Text(
                              stat['value'],
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Text(
                      stat['label'],
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.secondaryDark,
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  final dynamic icon;
  final HeroIconStyle style;
  final String label;
  final VoidCallback onTap;
  final String? badge;

  const _QuickActionButton({
    required this.icon,
    required this.style,
    required this.label,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(100),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              // Circular button
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.secondary, AppColors.secondaryDark],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.secondary.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Center(
                  child: HeroIcon(
                    icon,
                    style: style,
                    size: 24,
                    color: Colors.white,
                  ),
                ),
              ),
              // Badge
              if (badge != null)
                Positioned(
                  top: -4,
                  right: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.orange,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      badge!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 7,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: Color(0xFF374151),
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _TradeItem extends StatelessWidget {
  final Map<String, dynamic> trade;

  const _TradeItem({required this.trade});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        // Navigate to trade details screen
        if (trade['id'] != null) {
          context.push('/trade-details/${trade['id']}');
        }
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trade['item'] ?? 'Trade Item',
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      color: Colors.black,
                    ),
                  ),
                  Text(
                    'with ${trade['with'] ?? 'Unknown User'}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _getStatusColor(trade['status'] ?? 'pending'),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    trade['status'] ?? 'pending',
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      trade['date'] ?? '',
                      style: const TextStyle(fontSize: 10, color: Colors.grey),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.arrow_forward_ios,
                      size: 12,
                      color: Colors.grey,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'completed':
        return Colors.green;
      case 'accepted':
        return AppColors.secondary;
      case 'pending':
        return Colors.orange;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}

class _HelpRequestItem extends StatelessWidget {
  final String title;
  final String description;
  // Allow fractional hours (e.g., 1.5) instead of only integers.
  final num timeCredit;
  final String requester;
  final VoidCallback onAccept;

  const _HelpRequestItem({
    required this.title,
    required this.description,
    required this.timeCredit,
    required this.requester,
    required this.onAccept,
  });

  @override
  Widget build(BuildContext context) {
    // Format the time credit nicely: no decimals for whole hours, one decimal place otherwise.
    final String timeCreditLabel =
        (timeCredit % 1 == 0)
            ? timeCredit.toInt().toString()
            : timeCredit.toStringAsFixed(1);

    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 4),
          Text(description, style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                'Time Credit: ${timeCreditLabel}h',
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  color: AppColors.secondary,
                ),
              ),
              const Spacer(),
              Text(
                'By: $requester',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onAccept,
              child: const Text('Accept Request'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SmartMatchCard extends StatelessWidget {
  final Map<String, dynamic> listing;
  final VoidCallback onTap;

  const _SmartMatchCard({required this.listing, required this.onTap});

  String _formatPrice(dynamic price) {
    if (price == null) return '0';
    final numPrice = price is int ? price : (price is double ? price.toInt() : int.tryParse(price.toString()) ?? 0);
    return numPrice.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
  }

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
      if (!imageUrl.startsWith('http://') &&
          !imageUrl.startsWith('https://')) {
        print('Invalid image URL format: $imageUrl');
        imageUrl = null; // Invalid URL format
      }
    }

    // Get location from seller or listing
    String location = 'Unknown';
    final seller = listing['seller'] as Map<String, dynamic>?;
    if (seller != null) {
      final sellerState = seller['state'] as String?;
      final sellerLga = seller['lga'] as String?;
      if (sellerState != null && sellerState.isNotEmpty) {
        location = sellerLga != null && sellerLga.isNotEmpty 
            ? '$sellerLga, $sellerState' 
            : sellerState;
      } else {
        location = seller['location'] as String? ?? listing['location'] as String? ?? 'Unknown';
      }
    } else {
      location = listing['location'] as String? ?? 'Unknown';
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 140,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[200]!),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Image
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              child: Container(
                height: 90,
                width: double.infinity,
                color: Colors.grey[200],
                child:
                    imageUrl != null && imageUrl.isNotEmpty
                        ? Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: 90,
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Container(
                              color: Colors.grey[200],
                              child: const Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            );
                          },
                          errorBuilder:
                              (context, error, stackTrace) {
                                print('Image load error: $error');
                                return Container(
                                  color: Colors.grey[200],
                                  child: const Icon(
                                    Icons.image_not_supported,
                                    color: Colors.grey,
                                    size: 32,
                                  ),
                                );
                              },
                        )
                        : Container(
                          color: Colors.grey[200],
                          child: const Center(
                            child: Icon(
                              Icons.inventory_2,
                              color: Colors.grey,
                              size: 32,
                            ),
                          ),
                        ),
              ),
            ),

            // Content
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    listing['title'] ?? 'Unknown Item',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  if (listing['price'] != null && listing['price'] > 0)
                    Text(
                      '₦${_formatPrice(listing['price'])}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.green,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on,
                        size: 10,
                        color: Colors.grey[600],
                      ),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(
                          location,
                          style: TextStyle(
                            fontSize: 9,
                            color: Colors.grey[600],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
