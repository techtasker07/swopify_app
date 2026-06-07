import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../services/update_manager.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:heroicons/heroicons.dart';
import '../providers/auth_provider.dart';
import '../services/database_service.dart';
import 'enhanced_verification_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isLoading = true;

  // Form controllers
  late TextEditingController _currentPasswordController;
  late TextEditingController _newPasswordController;
  late TextEditingController _confirmPasswordController;

  // Settings states
  bool _showOnlineStatus = true;
  bool _anonymousReviews = false;
  bool _tradeUpdates = true;
  bool _newMessages = true;
  bool _ratingsReviews = true;
  bool _smartMatches = false;
  bool _marketingEmails = false;
  bool _twoFactorAuth = false;

  @override
  void initState() {
    super.initState();
    _currentPasswordController = TextEditingController();
    _newPasswordController = TextEditingController();
    _confirmPasswordController = TextEditingController();
    _loadUserData();
  }

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    if (authProvider.user != null) {
      try {
        await databaseService.getProfile(authProvider.user!.id);
        final preferences = await databaseService.getUserPreferences(
          authProvider.user!.id,
        );

        setState(() {
          // Load preferences
          if (preferences != null) {
            _showOnlineStatus = preferences['show_online_status'] ?? true;
            _anonymousReviews = preferences['anonymous_reviews'] ?? false;
            _tradeUpdates = preferences['notify_trade_updates'] ?? true;
            _newMessages = preferences['notify_new_messages'] ?? true;
            _ratingsReviews = preferences['notify_ratings'] ?? true;
            _smartMatches = preferences['notify_smart_matches'] ?? false;
            _marketingEmails = preferences['marketing_emails'] ?? false;
            _twoFactorAuth = preferences['two_factor_auth'] ?? false;
          }

          _isLoading = false;
        });
      } catch (e) {
        print('Error loading user data: $e');
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _updatePassword() async {
    if (_newPasswordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Passwords do not match')));
      return;
    }

    if (_newPasswordController.text.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password must be at least 6 characters')),
      );
      return;
    }

    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );
    try {
      await databaseService.updatePassword(_newPasswordController.text);
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated successfully')),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error updating password: $e')));
    }
  }

  Future<void> _savePreferences() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    if (authProvider.user != null) {
      try {
        await databaseService.updateUserPreferences(authProvider.user!.id, {
          'show_online_status': _showOnlineStatus,
          'anonymous_reviews': _anonymousReviews,
          'notify_trade_updates': _tradeUpdates,
          'notify_new_messages': _newMessages,
          'notify_ratings': _ratingsReviews,
          'notify_smart_matches': _smartMatches,
          'marketing_emails': _marketingEmails,
          'two_factor_auth': _twoFactorAuth,
        });
      } catch (e) {
        print('Error saving preferences: $e');
      }
    }
  }

  void _deleteAccount() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Delete Account'),
            content: const Text(
              'Are you sure you want to delete your account? This action cannot be undone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final authProvider = Provider.of<AuthProvider>(
                    context,
                    listen: false,
                  );
                  final databaseService = Provider.of<DatabaseService>(
                    context,
                    listen: false,
                  );
                  if (authProvider.user != null) {
                    try {
                      await databaseService.deleteAccount(
                        authProvider.user!.id,
                      );
                      Navigator.pop(context);
                    } catch (e) {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Error deleting account: $e')),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text(
                  'Delete',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Password & Security
          _SettingsCard(
            title: 'Password & Security',
            icon: HeroIcons.lockClosed,
            children: [
              _TextFieldSetting(
                label: 'Current Password',
                controller: _currentPasswordController,
                obscureText: true,
              ),

              const SizedBox(height: 12),

              _TextFieldSetting(
                label: 'New Password',
                controller: _newPasswordController,
                obscureText: true,
              ),

              const SizedBox(height: 12),

              _TextFieldSetting(
                label: 'Confirm New Password',
                controller: _confirmPasswordController,
                obscureText: true,
              ),

              const SizedBox(height: 16),

              _SwitchSetting(
                title: 'Two-Factor Authentication',
                subtitle: 'Extra security layer',
                value: _twoFactorAuth,
                onChanged: (value) {
                  setState(() => _twoFactorAuth = value);
                  _savePreferences();
                },
              ),

              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _updatePassword,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.secondary,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text(
                    'Update Password',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Notifications
          _SettingsCard(
            title: 'Notifications',
            icon: HeroIcons.bell,
            children: [
              _SwitchSetting(
                title: 'Trade Updates',
                subtitle: 'Trade status changes',
                value: _tradeUpdates,
                onChanged: (value) {
                  setState(() => _tradeUpdates = value);
                  _savePreferences();
                },
              ),

              const SizedBox(height: 12),

              _SwitchSetting(
                title: 'New Messages',
                subtitle: 'Chat notifications',
                value: _newMessages,
                onChanged: (value) {
                  setState(() => _newMessages = value);
                  _savePreferences();
                },
              ),

              const SizedBox(height: 12),

              _SwitchSetting(
                title: 'Ratings & Reviews',
                subtitle: 'When someone rates you',
                value: _ratingsReviews,
                onChanged: (value) {
                  setState(() => _ratingsReviews = value);
                  _savePreferences();
                },
              ),

              const SizedBox(height: 12),

              _SwitchSetting(
                title: 'Smart Matches',
                subtitle: 'Potential trade matches',
                value: _smartMatches,
                onChanged: (value) {
                  setState(() => _smartMatches = value);
                  _savePreferences();
                },
              ),

              const SizedBox(height: 12),

              _SwitchSetting(
                title: 'Marketing Emails',
                subtitle: 'News and promotions',
                value: _marketingEmails,
                onChanged: (value) {
                  setState(() => _marketingEmails = value);
                  _savePreferences();
                },
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Privacy
          _SettingsCard(
            title: 'Privacy',
            icon: HeroIcons.shieldCheck,
            children: [
              _SwitchSetting(
                title: 'Show Online Status',
                subtitle: 'Let others see when active',
                value: _showOnlineStatus,
                onChanged: (value) {
                  setState(() => _showOnlineStatus = value);
                  _savePreferences();
                },
              ),

              const SizedBox(height: 12),

              _NavigationSetting(
                title: 'Profile Visibility',
                subtitle: 'Who can see your profile',
                value: 'Everyone',
                onTap: () {},
              ),

              const SizedBox(height: 12),

              _SwitchSetting(
                title: 'Anonymous Reviews',
                subtitle: 'Hide your name in reviews',
                value: _anonymousReviews,
                onChanged: (value) {
                  setState(() => _anonymousReviews = value);
                  _savePreferences();
                },
              ),

              const SizedBox(height: 12),

              _NavigationSetting(
                title: 'Identity Verification',
                subtitle: 'Verify with BVN, NIN, or CAC',
                value: '',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const EnhancedVerificationScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(height: 12),

              _NavigationSetting(
                title: 'Contact Us',
                subtitle: 'Get help or send feedback',
                value: '',
                onTap: () => context.go('/contact-us'),
              ),

              const SizedBox(height: 12),

              _NavigationSetting(
                title: 'Customer Service Center',
                subtitle: 'Support resources & FAQs',
                value: '',
                onTap: () => context.go('/customer-service-center'),
              ),

              const SizedBox(height: 12),

              _NavigationSetting(
                title: 'Rate Us',
                subtitle: 'Share your experience with Swopify',
                value: '',
                onTap: () => context.go('/rate-us'),
              ),

              const SizedBox(height: 12),

              _NavigationSetting(
                title: 'Privacy Policy',
                subtitle: 'Read our privacy policy',
                value: '',
                onTap: () => context.go('/privacy-policy'),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Premium Membership
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.secondary, AppColors.secondaryDark],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    HeroIcon(
                      HeroIcons.star,
                      style: HeroIconStyle.solid,
                      color: Colors.yellow[400],
                      size: 24,
                    ),

                    const SizedBox(width: 8),

                    const Text(
                      'Premium Membership',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                const Text(
                  'Upgrade to Premium',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),

                const SizedBox(height: 4),

                const Text(
                  'Get unlimited listings, priority matching, and exclusive features',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white,
                    height: 1.4,
                  ),
                ),

                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {},
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.secondary,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Upgrade - ₦1,999.99/month'),
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Current Plan: Free',
                  style: TextStyle(fontSize: 12, color: Colors.white),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // App Information
          _SettingsCard(
            title: 'App Information',
            icon: HeroIcons.informationCircle,
            children: [
              FutureBuilder<Map<String, String>>(
                future: UpdateManager.instance.getCurrentVersionInfo(),
                builder: (context, snapshot) {
                  final versionInfo = snapshot.data ?? {};
                  return Column(
                    children: [
                      _InfoSetting(
                        title: 'Version',
                        value: versionInfo['version'] ?? 'Unknown',
                      ),
                      const SizedBox(height: 12),
                      _InfoSetting(
                        title: 'Build Number',
                        value: versionInfo['buildNumber'] ?? 'Unknown',
                      ),
                      const SizedBox(height: 12),
                      _ActionSetting(
                        title: 'Check for Updates',
                        subtitle: 'Manually check for app updates',
                        buttonText: 'Check Now',
                        onPressed: () async {
                          final updateInfo =
                              await UpdateManager.instance
                                  .forceCheckForUpdates();
                          if (mounted) {
                            if (updateInfo != null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Update available: v${updateInfo.versionNumber}',
                                  ),
                                  action: SnackBarAction(
                                    label: 'Download',
                                    onPressed: () {
                                      UpdateManager.instance
                                          .checkAndShowUpdateIfAvailable(
                                            context,
                                          );
                                    },
                                  ),
                                ),
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('You have the latest version'),
                                ),
                              );
                            }
                          }
                        },
                      ),
                    ],
                  );
                },
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Danger Zone
          _SettingsCard(
            title: 'Danger Zone',
            titleColor: Colors.red,
            icon: HeroIcons.exclamationTriangle,
            iconColor: Colors.red,
            children: [
              _ActionSetting(
                title: 'Log Out',
                subtitle: 'Sign out of your account',
                buttonText: 'Log Out',
                onPressed: () async {
                  final authProvider = Provider.of<AuthProvider>(
                    context,
                    listen: false,
                  );
                  await authProvider.signOut();
                  if (mounted) {
                    context.go('/auth');
                  }
                },
              ),

              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red[200]!),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Delete Account',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFFB91C1C),
                      ),
                    ),

                    const SizedBox(height: 4),

                    const Text(
                      'Permanently delete all data',
                      style: TextStyle(fontSize: 12, color: Color(0xFFDC2626)),
                    ),

                    const SizedBox(height: 12),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _deleteAccount,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: const Text(
                          'Delete',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 80), // Space for bottom navigation
        ],
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final String title;
  final dynamic icon;
  final Color? titleColor;
  final Color? iconColor;
  final List<Widget> children;

  const _SettingsCard({
    required this.title,
    required this.icon,
    required this.children,
    this.titleColor,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HeroIcon(
                icon,
                style: HeroIconStyle.outline,
                color: iconColor ?? Colors.grey[700],
                size: 20,
              ),

              const SizedBox(width: 8),

              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: titleColor ?? Colors.black,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          ...children,
        ],
      ),
    );
  }
}

class _TextFieldSetting extends StatelessWidget {
  final String label;
  final TextEditingController? controller;
  final bool obscureText;

  const _TextFieldSetting({
    required this.label,
    this.controller,
    this.obscureText = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Colors.black,
          ),
        ),

        const SizedBox(height: 4),

        TextField(
          controller: controller,
          obscureText: obscureText,
          maxLines: 1,
          decoration: InputDecoration(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppColors.secondary),
            ),
            filled: true,
            fillColor: Colors.grey[50],
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
          ),
        ),
      ],
    );
  }
}

class _SwitchSetting extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchSetting({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.black,
                ),
              ),

              const SizedBox(height: 2),

              Text(
                subtitle,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),

        Switch(
          value: value,
          onChanged: onChanged,
          activeColor: AppColors.secondary,
        ),
      ],
    );
  }
}

class _NavigationSetting extends StatelessWidget {
  final String title;
  final String subtitle;
  final String value;
  final VoidCallback onTap;

  const _NavigationSetting({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.black,
                    ),
                  ),

                  const SizedBox(height: 2),

                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),

            Row(
              children: [
                Text(
                  value,
                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                ),

                const SizedBox(width: 8),

                HeroIcon(
                  HeroIcons.chevronRight,
                  style: HeroIconStyle.outline,
                  color: Colors.grey[400],
                  size: 20,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoSetting extends StatelessWidget {
  final String title;
  final String value;

  const _InfoSetting({required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.black,
            ),
          ),
        ),
        Text(value, style: const TextStyle(fontSize: 14, color: Colors.grey)),
      ],
    );
  }
}

class _ActionSetting extends StatelessWidget {
  final String title;
  final String subtitle;
  final String buttonText;
  final VoidCallback onPressed;

  const _ActionSetting({
    required this.title,
    required this.subtitle,
    required this.buttonText,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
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
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Colors.black,
                  ),
                ),

                const SizedBox(height: 2),

                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),

          ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.grey[200],
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            child: Text(buttonText),
          ),
        ],
      ),
    );
  }
}
