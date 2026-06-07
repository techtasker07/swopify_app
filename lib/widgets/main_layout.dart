import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:heroicons/heroicons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../providers/auth_provider.dart';
import '../providers/location_provider.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';
import '../services/update_manager.dart';
import '../screens/listings_screen.dart';
import '../constants/app_colors.dart';

class MainLayout extends StatefulWidget {
  final Widget child;
  final List<Widget>? customAppBarActions;

  const MainLayout({super.key, required this.child, this.customAppBarActions});

  @override
  State<MainLayout> createState() => MainLayoutState();
}

const Map<String, String> _screenTitles = {
  '/dashboard': 'Home',
  '/listings': 'Listings',
  '/b2b': 'B2B Marketplace',
  '/my-listings': 'My Listings',
  '/messages': 'Messages',
  '/profile': 'Profile',
  '/notifications': 'Notifications',
  '/timebank': 'Time Banking',
  '/giftcards': 'Trade Coin',
  '/service-coin-marketplace': 'Service Coin',
  '/safezones': 'Safe Zones',
  '/settings': 'Settings',
  '/contact-us': 'Contact Us',
  '/privacy-policy': 'Privacy Policy',
  '/customer-service-center': 'Customer Service Center',
  '/security-center': 'Security Center',
  '/rate-us': 'Rate Us',
};

class MainLayoutState extends State<MainLayout> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  int _unreadNotifications = 0;
  NotificationProvider? _notificationProvider;
  StreamSubscription<List<Map<String, dynamic>>>?
  _notificationCountSubscription;

  // Routes that provide their own in-page app bar (e.g. multi-step flows)
  static const Set<String> _routesWithoutAppBar = {'/create-listing'};

  // Main navigation routes (bottom navigation)
  static const Set<String> _mainRoutes = {
    '/dashboard',
    '/listings',
    '/create-listing',
    '/messages',
    '/profile',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadUnreadNotificationCount();
    _initializeNotificationService();
    _startListeningToNotificationChanges();
    _checkForUpdates();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Refresh notification count when app comes to foreground
    if (state == AppLifecycleState.resumed) {
      _loadUnreadNotificationCount();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Update notification provider context when dependencies change
    if (_notificationProvider != null) {
      _notificationProvider!.updateContext(context);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notificationCountSubscription?.cancel();
    _notificationProvider?.dispose();
    super.dispose();
  }

  void _startListeningToNotificationChanges() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.user != null) {
      // Listen to real-time changes in notifications table
      _notificationCountSubscription = Supabase.instance.client
          .from('notifications')
          .stream(primaryKey: ['id'])
          .eq('user_id', authProvider.user!.id)
          .listen(
            (data) {
              // Recalculate unread count whenever notifications change
              final unreadCount =
                  data.where((n) => n['is_read'] == false).length;
              if (mounted) {
                setState(() => _unreadNotifications = unreadCount);
              }
            },
            onError: (error) {
              print('Error in notification stream: $error');
            },
          );
    }
  }

  // Method to immediately decrement notification count (for instant UI feedback)
  void decrementNotificationCount() {
    if (mounted && _unreadNotifications > 0) {
      setState(() => _unreadNotifications--);
    }
  }

  // Method to immediately set notification count to zero (for mark all as read)
  void clearNotificationCount() {
    if (mounted) {
      setState(() => _unreadNotifications = 0);
    }
  }

  void _initializeNotificationService() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.user != null) {
      print(
        'MainLayout: Initializing notification service for user ${authProvider.user!.id}',
      );
      _notificationProvider = NotificationProvider();
      _notificationProvider!.initialize(context, authProvider.user!.id);
    } else {
      print(
        'MainLayout: No user found, skipping notification service initialization',
      );
    }
  }

  Future<void> _loadUnreadNotificationCount() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    if (authProvider.user != null) {
      try {
        final count = await databaseService.getUnreadNotificationCount(
          authProvider.user!.id,
        );
        if (mounted) {
          setState(() => _unreadNotifications = count);
        }
      } catch (e) {
        print('Error loading unread notification count: $e');
      }
    }
  }

  void refreshNotificationCount() {
    _loadUnreadNotificationCount();
  }

  Future<void> _checkForUpdates() async {
    // Delay to ensure the app is fully loaded
    await Future.delayed(const Duration(seconds: 2));

    if (mounted) {
      UpdateManager.instance.checkAndShowUpdateIfAvailable(context);
    }
  }

  void _showListingsFilterDialog(BuildContext context) {
    // Trigger filter dialog through controller from listings screen
    if (ListingsScreenController.onFilterPressed != null) {
      ListingsScreenController.onFilterPressed!();
    }
  }

  final List<Map<String, dynamic>> _navItems = [
    {
      'icon': HeroIcons.chartBar,
      'style': HeroIconStyle.outline,
      'label': 'Dashboard',
      'route': '/dashboard',
    },
    {
      'icon': HeroIcons.globeAmericas,
      'style': HeroIconStyle.outline,
      'label': 'Explore',
      'route': '/listings',
    },
    {
      'icon': HeroIcons.plus,
      'style': HeroIconStyle.outline,
      'label': 'Create',
      'route': '/create-listing',
    },
    {
      'icon': HeroIcons.chatBubbleLeft,
      'style': HeroIconStyle.outline,
      'label': 'Messages',
      'route': '/messages',
    },
    {
      'icon': HeroIcons.user,
      'style': HeroIconStyle.outline,
      'label': 'Profile',
      'route': '/profile',
    },
  ];

  final List<Map<String, dynamic>> _sidebarCategories = [
    {
      'label': 'Main',
      'items': [
        {
          'icon': HeroIcons.chartBar,
          'style': HeroIconStyle.outline,
          'label': 'Dashboard',
          'route': '/dashboard',
        },
        {
          'icon': HeroIcons.globeAmericas,
          'style': HeroIconStyle.outline,
          'label': 'Explore Listings',
          'route': '/listings',
        },
        {
          'icon': HeroIcons.buildingOffice,
          'style': HeroIconStyle.outline,
          'label': 'B2B Marketplace',
          'route': '/b2b',
        },
        {
          'icon': HeroIcons.plus,
          'style': HeroIconStyle.outline,
          'label': 'Create Listing',
          'route': '/create-listing',
        },
        {
          'icon': HeroIcons.rectangleStack,
          'style': HeroIconStyle.outline,
          'label': 'My Listings',
          'route': '/my-listings',
        },
        {
          'icon': HeroIcons.chatBubbleLeft,
          'style': HeroIconStyle.outline,
          'label': 'Messages',
          'route': '/messages',
        },
        {
          'icon': HeroIcons.bell,
          'style': HeroIconStyle.outline,
          'label': 'Notifications',
          'route': '/notifications',
        },
        {
          'icon': HeroIcons.user,
          'style': HeroIconStyle.outline,
          'label': 'Profile',
          'route': '/profile',
        },
      ],
    },
    {
      'label': 'Trading Tools',
      'items': [
        {
          'icon': HeroIcons.clock,
          'style': HeroIconStyle.outline,
          'label': 'Time Bank',
          'route': '/timebank',
        },
        {
          'icon': HeroIcons.currencyBangladeshi,
          'style': HeroIconStyle.outline,
          'label': 'Trade Coin',
          'route': '/giftcards',
        },
        {
          'icon': HeroIcons.wrenchScrewdriver,
          'style': HeroIconStyle.outline,
          'label': 'Service Coin',
          'route': '/service-coin-marketplace',
        },
      ],
    },
    {
      'label': 'Community & Safety',
      'items': [
        {
          'icon': HeroIcons.users,
          'style': HeroIconStyle.outline,
          'label': 'Community',
          'route': '/community',
        },
        {
          'icon': HeroIcons.mapPin,
          'style': HeroIconStyle.outline,
          'label': 'Safe Zones',
          'route': '/safezones',
        },
      ],
    },
    {
      'label': 'Support & Legal',
      'collapsible': true,
      'items': [
        {
          'icon': HeroIcons.lifebuoy,
          'style': HeroIconStyle.outline,
          'label': 'Customer Service Center',
          'route': '/customer-service-center',
        },
        {
          'icon': HeroIcons.phone,
          'style': HeroIconStyle.outline,
          'label': 'Contact Us',
          'route': '/contact-us',
        },
        {
          'icon': HeroIcons.star,
          'style': HeroIconStyle.outline,
          'label': 'Rate Us',
          'route': '/rate-us',
        },
        {
          'icon': HeroIcons.shieldCheck,
          'style': HeroIconStyle.outline,
          'label': 'Privacy Policy',
          'route': '/privacy-policy',
        },
      ],
    },
  ];

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
    context.go(_navItems[index]['route']);
  }

  void _onSidebarItemTap(String route) {
    context.go(route);
  }

  Widget _buildSidebarItem(
    Map<String, dynamic> item,
    String currentRoute, {
    bool isDesktop = false,
  }) {
    final isSelected = currentRoute == item['route'];
    final isComingSoon =
        item['route'] == '/community' || item['route'] == '/safezones';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      decoration: BoxDecoration(
        color:
            isSelected
                ? const Color(0xFF32CD32).withOpacity(0.1)
                : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 4,
            height: 24,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF32CD32) : Colors.transparent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Expanded(
            child: ListTile(
              leading: HeroIcon(
                item['icon'],
                style: item['style'],
                color: isSelected ? const Color(0xFF073232) : Colors.grey[600],
                size: 20,
              ),
              title: Row(
                children: [
                  Text(
                    item['label'],
                    style: TextStyle(
                      color:
                          isSelected
                              ? const Color(0xFF073232)
                              : Colors.grey[800],
                      fontSize: 14,
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                  if (isComingSoon) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Coming Soon!',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              onTap:
                  isComingSoon
                      ? null
                      : () {
                        if (!isDesktop) {
                          Navigator.of(context).pop();
                        }
                        _onSidebarItemTap(item['route']);
                      },
              dense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _handleBackButton(BuildContext context) {
    final currentRoute = GoRouterState.of(context).uri.toString();

    // First check if we can pop (meaning we were pushed here)
    if (context.canPop()) {
      context.pop();
      return false; // Prevent default back behavior
    }

    // If we can't pop, handle based on current route
    if (_mainRoutes.contains(currentRoute)) {
      if (currentRoute != '/dashboard') {
        context.go('/dashboard');
        return false; // Prevent default back behavior
      } else {
        // If on dashboard, show exit confirmation
        _showExitConfirmation(context);
        return false; // Prevent default back behavior
      }
    }

    // For any other routes that can't pop, go to dashboard
    context.go('/dashboard');
    return false; // Prevent default back behavior
  }

  void _showExitConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Exit App'),
          content: const Text('Are you sure you want to exit Swopify?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                SystemNavigator.pop(); // Exit the app
              },
              child: const Text('Exit'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentRoute = GoRouterState.of(context).uri.toString();
    final isDesktop = MediaQuery.of(context).size.width >= 1024;
    final hideAppBar = _routesWithoutAppBar.contains(currentRoute);

    // Update selected index based on current route
    for (int i = 0; i < _navItems.length; i++) {
      if (currentRoute == _navItems[i]['route']) {
        _selectedIndex = i;
        break;
      }
    }

    final currentTitle = _screenTitles[currentRoute] ?? 'Swopify';

    return PopScope(
      canPop: false, // Always handle back button manually
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _handleBackButton(context);
        }
      },
      child: Scaffold(
        appBar:
            !isDesktop && !hideAppBar
                ? AppBar(
                  title: Text(
                    currentTitle,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  toolbarHeight: 48.0,
                  leading: Builder(
                    builder:
                        (context) => IconButton(
                          icon: const HeroIcon(
                            HeroIcons.bars3,
                            style: HeroIconStyle.outline,
                            size: 20,
                          ),
                          onPressed: () => Scaffold.of(context).openDrawer(),
                        ),
                  ),
                  actions: [
                    if (widget.customAppBarActions != null)
                      ...widget.customAppBarActions!,
                    // Show filter button for listings screen, notification button for others
                    if (currentRoute == '/listings')
                      Container(
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF32CD32).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: IconButton(
                          icon: const HeroIcon(
                            HeroIcons.adjustmentsHorizontal,
                            style: HeroIconStyle.outline,
                            color: Color(0xFF32CD32),
                            size: 20,
                          ),
                          onPressed: () {
                            _showListingsFilterDialog(context);
                          },
                          tooltip: 'Filter & Sort',
                        ),
                      )
                    else
                      Stack(
                        children: [
                          IconButton(
                            icon: const HeroIcon(
                              HeroIcons.bell,
                              style: HeroIconStyle.outline,
                              size: 20,
                            ),
                            onPressed: () {
                              context.go('/notifications');
                              // Refresh count when opening notifications
                              Future.delayed(
                                const Duration(milliseconds: 500),
                                () {
                                  refreshNotificationCount();
                                },
                              );
                            },
                          ),
                          if (_unreadNotifications > 0)
                            Positioned(
                              right: 8,
                              top: 8,
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  color: Colors.red,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                constraints: const BoxConstraints(
                                  minWidth: 14,
                                  minHeight: 14,
                                ),
                                child: Text(
                                  _unreadNotifications > 99
                                      ? '99+'
                                      : _unreadNotifications.toString(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                  bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(14),
                    child: Consumer<LocationProvider>(
                      builder: (context, locationProvider, child) {
                        if (locationProvider.currentState != null) {
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            color: const Color(0xFF32CD32).withOpacity(0.1),
                            child: Text(
                              'You are in ${locationProvider.currentState}',
                              style: const TextStyle(
                                color: Color(0xFF073232),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                )
                : null,

        drawer:
            !isDesktop
                ? Drawer(
                  child: Column(
                    children: [
                      // Drawer Header (professional minimal)
                      Container(
                        padding: EdgeInsets.only(
                          top: MediaQuery.of(context).padding.top,
                        ),
                        decoration: const BoxDecoration(color: Colors.white),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 16, 8, 16),
                              child: Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: const Color(
                                        0xFF32CD32,
                                      ).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: const Color(0xFF32CD32),
                                        width: 1,
                                      ),
                                    ),
                                    child: Image.asset(
                                      'assets/icons/swopify.png',
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  const Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Swopify',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.black,
                                            letterSpacing: 0.2,
                                          ),
                                        ),
                                        SizedBox(height: 2),
                                        Text(
                                          'Trade with Trust',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: HeroIcon(
                                      HeroIcons.cog6Tooth,
                                      style: HeroIconStyle.outline,
                                      color: Colors.grey,
                                    ),
                                    onPressed: () {
                                      Navigator.of(context).pop();
                                      _onSidebarItemTap('/settings');
                                    },
                                  ),
                                ],
                              ),
                            ),
                            Divider(height: 1, color: Colors.grey[200]),
                          ],
                        ),
                      ),

                      // Navigation Items
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          children: [
                            for (final category in _sidebarCategories) ...[
                              if (category['collapsible'] == true)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  child: ExpansionTile(
                                    tilePadding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    title: Text(
                                      category['label'],
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    children: [
                                      for (final item in category['items'])
                                        _buildSidebarItem(
                                          item as Map<String, dynamic>,
                                          currentRoute,
                                        ),
                                    ],
                                  ),
                                )
                              else
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 24,
                                        ),
                                        child: Text(
                                          category['label'],
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.grey,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      for (final item in category['items'])
                                        _buildSidebarItem(
                                          item as Map<String, dynamic>,
                                          currentRoute,
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                )
                : null,

        body: Row(
          children: [
            // Desktop Sidebar
            if (isDesktop)
              Container(
                width: 280,
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(right: BorderSide(color: Colors.grey[200]!)),
                ),
                child: Column(
                  children: [
                    // Header
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: Colors.grey[200]!),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.primary,
                                width: 1,
                              ),
                            ),
                            child: Image.asset(
                              'assets/icons/swopify.png',
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Swopify',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.black,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Trade with Trust',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: HeroIcon(
                              HeroIcons.cog6Tooth,
                              style: HeroIconStyle.outline,
                              color: Colors.grey,
                              size: 20,
                            ),
                            onPressed: () => _onSidebarItemTap('/settings'),
                          ),
                        ],
                      ),
                    ),

                    // Navigation Items
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        children: [
                          for (final category in _sidebarCategories) ...[
                            if (category['collapsible'] == true)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: ExpansionTile(
                                  tilePadding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  title: Text(
                                    category['label'],
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  children: [
                                    for (final item in category['items'])
                                      _buildSidebarItem(
                                        item as Map<String, dynamic>,
                                        currentRoute,
                                        isDesktop: true,
                                      ),
                                  ],
                                ),
                              )
                            else
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 24,
                                      ),
                                      child: Text(
                                        category['label'],
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.grey,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    for (final item in category['items'])
                                      _buildSidebarItem(
                                        item as Map<String, dynamic>,
                                        currentRoute,
                                        isDesktop: true,
                                      ),
                                  ],
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),

            // Main Content
            Expanded(
              child: Container(color: Colors.grey[50], child: widget.child),
            ),
          ],
        ),

        // Mobile Bottom Navigation
        bottomNavigationBar:
            !isDesktop
                ? Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Custom Shaped Bottom Nav with Notch
                    CustomPaint(
                      painter: _BottomNavPainter(),
                      child: Container(
                        height: 70,
                        padding: EdgeInsets.only(
                          bottom: MediaQuery.of(context).padding.bottom,
                        ),
                      ),
                    ),
                    // Navigation Items
                    Container(
                      height: 70 + MediaQuery.of(context).padding.bottom,
                      padding: EdgeInsets.only(
                        bottom: MediaQuery.of(context).padding.bottom,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children:
                            _navItems.asMap().entries.map((entry) {
                              final index = entry.key;
                              final item = entry.value;
                              final isSelected = _selectedIndex == index;
                              final isCenterButton =
                                  index == 2; // "Create" button

                              if (isCenterButton) {
                                // Center floating action button with animated ring
                                return Expanded(
                                  child: Container(
                                    alignment: Alignment.center,
                                    transform: Matrix4.translationValues(
                                      0,
                                      -20,
                                      0,
                                    ),
                                    child: GestureDetector(
                                      onTap: () => _onItemTapped(index),
                                      child: _AnimatedRingButton(
                                        icon: item['icon'],
                                      ),
                                    ),
                                  ),
                                );
                              }

                              // Regular navigation items
                              return Expanded(
                                child: GestureDetector(
                                  onTap: () => _onItemTapped(index),
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    padding: const EdgeInsets.only(
                                      bottom: 8,
                                      top: 8,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        HeroIcon(
                                          item['icon'],
                                          color:
                                              isSelected
                                                  ? Colors.white
                                                  : Colors.white.withOpacity(
                                                    0.6,
                                                  ),
                                          size: 24,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          item['label'],
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight:
                                                isSelected
                                                    ? FontWeight.w600
                                                    : FontWeight.w500,
                                            color:
                                                isSelected
                                                    ? Colors.white
                                                    : Colors.white.withOpacity(
                                                      0.6,
                                                    ),
                                            letterSpacing: 0.1,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                      ),
                    ),
                  ],
                )
                : null,
      ),
    );
  }
}

// Animated ring button widget for the center create button
class _AnimatedRingButton extends StatefulWidget {
  final HeroIcons icon;

  const _AnimatedRingButton({required this.icon});

  @override
  State<_AnimatedRingButton> createState() => _AnimatedRingButtonState();
}

class _AnimatedRingButtonState extends State<_AnimatedRingButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat();

    _animation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Stack(
          alignment: Alignment.center,
          children: [
            // Animated ring effect
            Container(
              width: 60 + (_animation.value * 20),
              height: 60 + (_animation.value * 20),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(
                    0xFF66BB6A,
                  ).withOpacity(1 - _animation.value),
                  width: 3,
                ),
              ),
            ),
            // Main button
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFF32CD32), Color(0xFF28A428)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF32CD32).withOpacity(0.6),
                    blurRadius: 20,
                    spreadRadius: 2,
                    offset: const Offset(0, 6),
                  ),
                  BoxShadow(
                    color: const Color(0xFF073232).withOpacity(0.4),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: HeroIcon(widget.icon, color: Colors.white, size: 28),
            ),
          ],
        );
      },
    );
  }
}

// Custom painter for bottom navigation with curved notch
class _BottomNavPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = const Color(0xFF073232)
          ..style = PaintingStyle.fill;

    final path = Path();

    // Start from bottom left
    path.moveTo(0, 0);

    // Draw to the start of the curve (left side)
    path.lineTo(size.width * 0.35, 0);

    // Create the curved notch for the center button
    // Control points for smooth bezier curve
    path.quadraticBezierTo(size.width * 0.40, 0, size.width * 0.43, 10);

    path.quadraticBezierTo(size.width * 0.47, 20, size.width * 0.50, 20);

    path.quadraticBezierTo(size.width * 0.53, 20, size.width * 0.57, 10);

    path.quadraticBezierTo(size.width * 0.60, 0, size.width * 0.65, 0);

    // Draw to the right edge
    path.lineTo(size.width, 0);

    // Draw down the right side
    path.lineTo(size.width, size.height);

    // Draw bottom edge
    path.lineTo(0, size.height);

    // Close path
    path.close();

    // Draw shadow
    canvas.drawShadow(path, Colors.black.withOpacity(0.15), 8, false);

    // Draw the main shape
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
