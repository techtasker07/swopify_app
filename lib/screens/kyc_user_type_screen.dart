import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons/heroicons.dart';

class KycUserTypeScreen extends StatefulWidget {
  const KycUserTypeScreen({super.key});

  @override
  State<KycUserTypeScreen> createState() => _KycUserTypeScreenState();
}

class _KycUserTypeScreenState extends State<KycUserTypeScreen> {
  String? _selectedUserType;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('Account Setup'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const HeroIcon(HeroIcons.arrowLeft, style: HeroIconStyle.outline),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Fixed header section
            Padding(
              padding: const EdgeInsets.fromLTRB(24.0, 24.0, 24.0, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Progress indicator
                  Container(
                    width: double.infinity,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: 0.25, // 1/4 progress
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.secondary,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 32),
                  
                  // Header
                  const Text(
                    'What type of account would you like?',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  
                  const SizedBox(height: 12),
                  
                  const Text(
                    'Choose the account type that best describes how you plan to use Swopify.',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            
            // Scrollable content section
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24.0, 40.0, 24.0, 24.0),
                child: Column(
                  children: [
                    _UserTypeCard(
                      icon: HeroIcons.user,
                      title: 'Personal Account',
                      description: 'For individuals looking to trade personal items and services with others in their community.',
                      features: [
                        'Trade personal items',
                        'Access to P2P marketplace',
                        'Time banking for services',
                        'Community safe zones',
                      ],
                      isSelected: _selectedUserType == 'personal',
                      onTap: () => setState(() => _selectedUserType = 'personal'),
                    ),
                    
                    const SizedBox(height: 20),
                    
                    _UserTypeCard(
                      icon: HeroIcons.buildingOffice,
                      title: 'Business Account',
                      description: 'For businesses and professionals offering commercial services and products.',
                      features: [
                        'Business profile & branding',
                        'Access to B2B marketplace',
                        'Professional service listings',
                        'Business verification badge',
                      ],
                      isSelected: _selectedUserType == 'business',
                      onTap: () => setState(() => _selectedUserType = 'business'),
                      badge: 'Professional',
                    ),
                    
                    // Extra spacing to ensure content doesn't get hidden behind button
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),
            
            // Fixed continue button at bottom
            Container(
              padding: const EdgeInsets.all(24.0),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                border: Border(
                  top: BorderSide(
                    color: Colors.grey[200]!,
                    width: 1,
                  ),
                ),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _selectedUserType != null ? _handleContinue : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.secondary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Continue',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleContinue() {
    // Navigate to security screen first, passing the user type
    context.push('/kyc/security?type=$_selectedUserType');
  }
}

class _UserTypeCard extends StatelessWidget {
  final HeroIcons icon;
  final String title;
  final String description;
  final List<String> features;
  final bool isSelected;
  final VoidCallback onTap;
  final String? badge;

  const _UserTypeCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.features,
    required this.isSelected,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.secondary : Colors.grey[300]!,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected 
                ? AppColors.secondary.withOpacity(0.1)
                : Colors.black.withOpacity(0.05),
              blurRadius: isSelected ? 12 : 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isSelected 
                      ? AppColors.secondary.withOpacity(0.1)
                      : Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: HeroIcon(
                    icon,
                    style: HeroIconStyle.outline,
                    color: isSelected ? AppColors.secondary : Colors.grey[600],
                    size: 24,
                  ),
                ),
                
                const SizedBox(width: 16),
                
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: isSelected ? AppColors.secondary : Colors.black87,
                            ),
                          ),
                          if (badge != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.orange,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                badge!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.grey,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                
                if (isSelected)
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppColors.secondary,
                      shape: BoxShape.circle,
                    ),
                    child: const HeroIcon(
                      HeroIcons.check,
                      style: HeroIconStyle.outline,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
              ],
            ),
            
            const SizedBox(height: 16),
            
            // Features list
            Column(
              children: features.map((feature) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    HeroIcon(
                      HeroIcons.checkCircle,
                      style: HeroIconStyle.solid,
                      color: isSelected ? const Color(0xFF10B981) : Colors.grey[400],
                      size: 16,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      feature,
                      style: TextStyle(
                        fontSize: 14,
                        color: isSelected ? Colors.black87 : Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              )).toList(),
            ),
          ],
        ),
      ),
    );
  }
}