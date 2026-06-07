import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons/heroicons.dart';

class CustomerServiceCenterScreen extends StatelessWidget {
  const CustomerServiceCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Get help, manage support requests, and find quick answers.',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 24),

          _SupportCard(
            icon: HeroIcons.questionMarkCircle,
            title: 'Help Center & FAQs',
            description: 'Browse common questions about trading, safety and your account.',
            actionLabel: 'Coming Soon',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Help Center is coming soon. Use Contact Us to reach support.'),
                ),
              );
            },
          ),

          const SizedBox(height: 16),

          _SupportCard(
            icon: HeroIcons.chatBubbleLeftRight,
            title: 'Contact Support',
            description: 'Send a detailed message to our support team.',
            actionLabel: 'Go to Contact Us',
            onPressed: () => context.go('/contact-us'),
          ),

          const SizedBox(height: 16),

          _SupportCard(
            icon: HeroIcons.shieldCheck,
            title: 'Report a Safety Issue',
            description: 'Flag suspicious activity or behaviour in the community.',
            actionLabel: 'Report via Contact Us',
            onPressed: () => context.go('/contact-us'),
          ),

          const SizedBox(height: 80),
        ],
      ),
    );
  }
}

class _SupportCard extends StatelessWidget {
  final dynamic icon;
  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback onPressed;

  const _SupportCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.secondary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: HeroIcon(
              icon,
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
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ElevatedButton(
                    onPressed: onPressed,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    ),
                    child: Text(actionLabel),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

