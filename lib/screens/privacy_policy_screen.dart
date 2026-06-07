import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPolicySubsection(
              '1. Introduction',
              'Welcome to SWOPIFY. We are committed to protecting your privacy. This Privacy Policy explains how we collect, use, disclose, and safeguard your information when you use our trade-by-barter platform. By using SWOPIFY, you consent to the data practices described in this policy.',
            ),
            _buildPolicySubsection(
              '2. Information We Collect',
              'Personal Data: Name, email address, phone number, profile information, NIN/BVN and images you upload.\n\nTransaction Data: Details of items you list, offers you make, communications with other users, and trade history.\n\nTechnical Data: IP address, browser type, device information, and usage data through cookies and similar technologies.',
            ),
            _buildPolicySubsection(
              '3. How We Use Your Information',
              'We use the information we collect to:\n• Facilitate and manage the bartering platform.\n• Communicate with you about your account and trades.\n• Personalize your experience and connect you with potential trade partners.\n• Ensure the safety and security of our community and prevent fraud.',
            ),
            _buildPolicySubsection(
              '4. User-to-User Communication and Disclosure',
              'You understand and agree that:\n\nCommunications are Public: Any information you post on your public profile or in public feed areas is visible to other users.\n\nDirect Messaging: While we provide a direct messaging service, we do not monitor, screen, or censor private communications between users. You are solely responsible for your interactions.\n\nInformation Sharing for Trades: By engaging in a trade, you may choose to share personal contact or location information (e.g., address for meet-up) with another user. SWOPIFY IS NOT RESPONSIBLE FOR THE USE OR MISUSE OF ANY PERSONAL INFORMATION YOU VOLUNTARILY SHARE WITH OTHER USERS.',
            ),
            _buildPolicySubsection(
              '5. Data Retention & Security',
              'We retain your information only as long as necessary for the purposes outlined in this policy. We implement reasonable security measures; however, we cannot guarantee absolute security.',
            ),
            _buildPolicySubsection(
              '6. Your Choices',
              'You can access and update your personal information through your account settings.',
            ),
            _buildPolicySubsection(
              '7. Changes to This Policy',
              'We may update this policy. We will notify you of any changes by posting the new policy on this page.',
            ),
            _buildPolicySubsection(
              '8. Contact Us',
              'If you have questions, contact us at: admin@swopify.co',
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildPolicySubsection(String title, String content) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.secondary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: AppColors.secondary.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.secondaryDark,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            content,
            style: TextStyle(
              fontSize: 14,
              color: AppColors.secondary,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}
