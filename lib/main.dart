import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'constants/app_colors.dart';
import 'screens/auth_screen.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/listings_screen.dart';
import 'screens/listing_details_screen.dart';
import 'screens/enhanced_create_listing_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/messaging_screen.dart';
import 'screens/time_banking_screen.dart';
import 'screens/gift_card_screen.dart';
import 'screens/trade_coin_marketplace_screen.dart';
import 'screens/service_coin_marketplace_screen.dart';
import 'screens/safe_zones_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/contact_us_screen.dart';
import 'screens/privacy_policy_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/notification_details_screen.dart';
import 'screens/notification_followup_screen.dart';
import 'screens/my_listings_screen.dart';
import 'screens/user_profile_screen.dart';
import 'screens/chat_screen.dart';
import 'screens/trade_details_screen.dart';
import 'screens/trades_screen.dart';
import 'screens/customer_service_center_screen.dart';
import 'screens/rate_us_screen.dart';
import 'screens/kyc_user_type_screen.dart';
import 'screens/kyc_security_screen.dart';
import 'screens/kyc_personal_details_screen.dart';
import 'screens/kyc_business_details_screen.dart';
import 'screens/enhanced_verification_screen.dart';
import 'screens/b2b_listings_screen.dart';
import 'screens/b2b_listing_details_screen.dart';
import 'screens/business_profile_screen.dart';
import 'services/auth_service.dart';
import 'services/database_service.dart';
import 'services/update_manager.dart';
import 'providers/auth_provider.dart';
import 'providers/navigation_provider.dart';
import 'providers/location_provider.dart';
import 'widgets/main_layout.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await dotenv.load(fileName: "assets/.env");

    await Supabase.initialize(
      url: dotenv.env['SUPABASE_PROJECT_URL']!,
      anonKey: dotenv.env['SUPABASE_ANON_PUBLIC_KEY']!,
    );

    // Initialize update manager
    UpdateManager.instance.initialize(DatabaseService());
  } catch (e) {
    // In case of error, run app without Supabase for now
    print('Error initializing app: $e');
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => NavigationProvider()),
        ChangeNotifierProvider(create: (_) => LocationProvider()),
        Provider(create: (_) => AuthService()),
        Provider(create: (_) => DatabaseService()),
      ],
      child: MaterialApp.router(
        title: 'Swopify',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppColors.primary,
            primary: AppColors.primary,
            secondary: AppColors.secondary,
            surface: AppColors.background,
            background: AppColors.background,
          ),
          scaffoldBackgroundColor: AppColors.background,
          useMaterial3: true,
          textTheme: TextTheme(
            // All text: Roboto with smaller sizes
            displayLarge: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 48,
              fontWeight: FontWeight.w400,
            ),
            displayMedium: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 40,
              fontWeight: FontWeight.w400,
            ),
            displaySmall: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 32,
              fontWeight: FontWeight.w400,
            ),
            headlineLarge: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 28,
              fontWeight: FontWeight.w400,
            ),
            headlineMedium: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 24,
              fontWeight: FontWeight.w400,
            ),
            headlineSmall: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 20,
              fontWeight: FontWeight.w400,
            ),
            titleLarge: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
            titleMedium: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
            titleSmall: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
            bodyLarge: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
            bodyMedium: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 12,
              fontWeight: FontWeight.w400,
            ),
            bodySmall: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 11,
              fontWeight: FontWeight.w400,
            ),
            // Button texts: Roboto
            labelLarge: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
            labelMedium: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
            labelSmall: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
          // Ensure buttons use Roboto
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              textStyle: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(
              textStyle: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              textStyle: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              textStyle: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        routerConfig: _router,
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}

final GoRouter _router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (context, state) => const AuthWrapper()),
    GoRoute(path: '/auth', builder: (context, state) => const AuthScreen()),
    GoRoute(path: '/forgot-password', builder: (context, state) => const ForgotPasswordScreen()),
    // KYC Routes (outside main layout)
    GoRoute(
      path: '/kyc/user-type',
      builder: (context, state) => const KycUserTypeScreen(),
    ),
    GoRoute(
      path: '/kyc/security',
      builder: (context, state) {
        final userType = state.uri.queryParameters['type'] ?? 'personal';
        return KycSecurityScreen(userType: userType);
      },
    ),
    GoRoute(
      path: '/kyc/personal-details',
      builder: (context, state) => const KycPersonalDetailsScreen(),
    ),
    GoRoute(
      path: '/kyc/business-details',
      builder: (context, state) => const KycBusinessDetailsScreen(),
    ),
    GoRoute(
      path: '/verification',
      builder: (context, state) => const EnhancedVerificationScreen(),
    ),
    // Shell route that provides a single shared MainLayout with bottom navigation
    ShellRoute(
      builder: (context, state, child) => MainLayout(child: child),
      routes: [
        GoRoute(
          path: '/dashboard',
          builder: (context, state) => const DashboardScreen(),
        ),
        GoRoute(
          path: '/listings',
          builder: (context, state) => const ListingsScreen(),
        ),
        GoRoute(
          path: '/b2b',
          builder: (context, state) => const B2BListingsScreen(),
        ),
        GoRoute(
          path: '/create-listing',
          builder: (context, state) {
            final marketType = state.uri.queryParameters['type'];
            return EnhancedCreateListingScreen(initialMarketType: marketType);
          },
        ),
        GoRoute(
          path: '/messages',
          builder: (context, state) => const MessagingScreen(),
        ),
        GoRoute(
          path: '/profile',
          builder: (context, state) => const ProfileScreen(),
        ),
        // Detail and secondary screens that should still use the shared layout
        GoRoute(
          path: '/listing-details/:id',
          builder: (context, state) {
            final listingId = state.pathParameters['id']!;
            return ListingDetailsScreen(listingId: listingId);
          },
        ),
        GoRoute(
          path: '/b2b-listing-details/:id',
          builder: (context, state) {
            final listingId = state.pathParameters['id']!;
            return B2BListingDetailsScreen(listingId: listingId);
          },
        ),
        GoRoute(
          path: '/business-profile/:id',
          builder: (context, state) {
            final businessId = state.pathParameters['id']!;
            return BusinessProfileScreen(businessId: businessId);
          },
        ),
        GoRoute(
          path: '/my-listings',
          builder: (context, state) => const MyListingsScreen(),
        ),
        GoRoute(
          path: '/timebank',
          builder: (context, state) => const TimeBankingScreen(),
        ),
        GoRoute(
          path: '/giftcards',
          builder: (context, state) => const GiftCardScreen(),
        ),
        GoRoute(
          path: '/trade-coin-marketplace',
          builder: (context, state) => const TradeCoinMarketplaceScreen(),
        ),
        GoRoute(
          path: '/service-coin-marketplace',
          builder: (context, state) => const ServiceCoinMarketplaceScreen(),
        ),
        GoRoute(
          path: '/safezones',
          builder: (context, state) => const SafeZonesScreen(),
        ),
        GoRoute(
          path: '/settings',
          builder: (context, state) => const SettingsScreen(),
        ),
        GoRoute(
          path: '/customer-service-center',
          builder: (context, state) => const CustomerServiceCenterScreen(),
        ),
        GoRoute(
          path: '/rate-us',
          builder: (context, state) => const RateUsScreen(),
        ),
        GoRoute(
          path: '/contact-us',
          builder: (context, state) => const ContactUsScreen(),
        ),
        GoRoute(
          path: '/privacy-policy',
          builder: (context, state) => const PrivacyPolicyScreen(),
        ),
        GoRoute(
          path: '/notifications',
          builder: (context, state) => const NotificationsScreen(),
        ),
        GoRoute(
          path: '/notification-details/:id',
          builder: (context, state) {
            final notificationId = state.pathParameters['id']!;
            return NotificationDetailsScreen(notificationId: notificationId);
          },
        ),
        GoRoute(
          path: '/notification-followup/:id',
          builder: (context, state) {
            final notificationId = state.pathParameters['id']!;
            final action = state.uri.queryParameters['action'] ?? '';
            return NotificationFollowupScreen(
              notificationId: notificationId,
              action: action,
            );
          },
        ),
        GoRoute(
          path: '/chat/:id',
          builder: (context, state) {
            final conversationId = state.pathParameters['id']!;
            return ChatScreen(conversationId: conversationId);
          },
        ),
        GoRoute(
          path: '/trade-details/:id',
          builder: (context, state) {
            final tradeId = state.pathParameters['id']!;
            return TradeDetailsScreen(tradeId: tradeId);
          },
        ),
        GoRoute(
          path: '/trades',
          builder: (context, state) {
            final tabIndex =
                int.tryParse(state.uri.queryParameters['tab'] ?? '0') ?? 0;
            return TradesScreen(initialTabIndex: tabIndex);
          },
        ),
      ],
    ),
    GoRoute(
      path: '/user-profile/:userId',
      builder: (context, state) {
        final userId = state.pathParameters['userId']!;
        return UserProfileScreen(userId: userId);
      },
    ),
  ],
);

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        if (authProvider.isLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // Schedule navigation after build
        WidgetsBinding.instance.addPostFrameCallback((_) {
          context.go('/auth');
        });

        // Return a placeholder while navigating
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      },
    );
  }
}
