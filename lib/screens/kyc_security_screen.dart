import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons/heroicons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';

class KycSecurityScreen extends StatefulWidget {
  final String userType; // 'personal' or 'business'
  
  const KycSecurityScreen({
    Key? key,
    required this.userType,
  }) : super(key: key);

  @override
  State<KycSecurityScreen> createState() => _KycSecurityScreenState();
}

class _KycSecurityScreenState extends State<KycSecurityScreen> {
  final _formKey = GlobalKey<FormState>();
  final _answerController = TextEditingController();
  
  List<Map<String, dynamic>> _securityQuestions = [];
  String? _selectedQuestionId;
  bool _isLoadingQuestions = true;
  bool _isSubmitting = false;
  
  // Privacy preferences
  bool _showOnlineStatus = true;
  bool _allowDirectMessages = true;
  bool _showPhoneNumber = false;
  bool _showEmail = false;

  @override
  void initState() {
    super.initState();
    _loadSecurityQuestions();
  }

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  Future<void> _loadSecurityQuestions() async {
    try {
      final response = await Supabase.instance.client
          .from('security_questions')
          .select('id, question')
          .order('question');

      setState(() {
        _securityQuestions = List<Map<String, dynamic>>.from(response);
        _isLoadingQuestions = false;
      });
    } catch (e) {
      setState(() => _isLoadingQuestions = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading security questions: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _handleContinue() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      
      if (authProvider.user != null) {
        // Save security question using the helper function
        final result = await Supabase.instance.client.rpc(
          'set_security_question',
          params: {
            'p_user_id': authProvider.user!.id,
            'p_question_id': _selectedQuestionId,
            'p_answer': _answerController.text.trim(),
          },
        );

        if (result == false) {
          throw Exception('Failed to save security question');
        }

        // Save privacy preferences
        await Supabase.instance.client
            .from('profiles')
            .update({
              'show_online_status': _showOnlineStatus,
              'allow_direct_messages': _allowDirectMessages,
              'show_phone_number': _showPhoneNumber,
              'show_email': _showEmail,
            })
            .eq('id', authProvider.user!.id);

        if (mounted) {
          // Navigate to appropriate details screen based on user type
          if (widget.userType == 'business') {
            context.push('/kyc/business-details');
          } else {
            context.push('/kyc/personal-details');
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving security settings: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('Security & Privacy'),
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
            // Progress indicator
            Container(
              margin: const EdgeInsets.all(24),
              width: double.infinity,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: 0.50, // 2/4 progress
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.secondary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      const Text(
                        'Secure Your Account',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),

                      const SizedBox(height: 12),

                      const Text(
                        'Set up security and privacy preferences to protect your account and control your information.',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                          height: 1.5,
                        ),
                      ),

                      const SizedBox(height: 32),

                      // Security Question Section
                      _buildSectionCard(
                        icon: HeroIcons.shieldCheck,
                        title: 'Security Question',
                        subtitle: 'Used to verify your identity if you forget your password',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 16),
                            
                            // Info box
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.blue[50],
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.blue[200]!),
                              ),
                              child: Row(
                                children: [
                                  HeroIcon(
                                    HeroIcons.informationCircle,
                                    style: HeroIconStyle.solid,
                                    color: Colors.blue[700],
                                    size: 20,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Choose a question you\'ll remember. Your answer is case-insensitive and will help you reset your password if needed.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.blue[900],
                                        height: 1.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 20),

                            // Question Dropdown
                            if (_isLoadingQuestions)
                              const Center(child: CircularProgressIndicator())
                            else
                              DropdownButtonFormField<String>(
                                value: _selectedQuestionId,
                                decoration: _inputDecoration(
                                  'Select a security question',
                                  HeroIcons.questionMarkCircle,
                                ),
                                isExpanded: true,
                                items: _securityQuestions.map((q) {
                                  return DropdownMenuItem<String>(
                                    value: q['id'] as String,
                                    child: Text(
                                      q['question'] as String,
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                  );
                                }).toList(),
                                onChanged: (value) {
                                  setState(() => _selectedQuestionId = value);
                                },
                                validator: (value) {
                                  if (value == null) {
                                    return 'Please select a security question';
                                  }
                                  return null;
                                },
                              ),

                            const SizedBox(height: 16),

                            // Answer Field
                            TextFormField(
                              controller: _answerController,
                              decoration: _inputDecoration(
                                'Enter your answer',
                                HeroIcons.key,
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter your answer';
                                }
                                if (value.length < 2) {
                                  return 'Answer must be at least 2 characters';
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 12),

                            // Helper text
                            Row(
                              children: [
                                HeroIcon(
                                  HeroIcons.checkCircle,
                                  style: HeroIconStyle.solid,
                                  color: Colors.green[600],
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Your answer is encrypted and stored securely',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Privacy Preferences Section
                      _buildSectionCard(
                        icon: HeroIcons.lockClosed,
                        title: 'Privacy Preferences',
                        subtitle: 'Control what information is visible to other users',
                        child: Column(
                          children: [
                            const SizedBox(height: 16),
                            
                            _buildPrivacyToggle(
                              title: 'Show Online Status',
                              subtitle: 'Let others see when you\'re active',
                              value: _showOnlineStatus,
                              onChanged: (value) {
                                setState(() => _showOnlineStatus = value);
                              },
                            ),

                            const Divider(height: 24),

                            _buildPrivacyToggle(
                              title: 'Allow Direct Messages',
                              subtitle: 'Let other users send you messages',
                              value: _allowDirectMessages,
                              onChanged: (value) {
                                setState(() => _allowDirectMessages = value);
                              },
                            ),

                            const Divider(height: 24),

                            _buildPrivacyToggle(
                              title: 'Show Phone Number',
                              subtitle: 'Display your phone number on your profile',
                              value: _showPhoneNumber,
                              onChanged: (value) {
                                setState(() => _showPhoneNumber = value);
                              },
                            ),

                            const Divider(height: 24),

                            _buildPrivacyToggle(
                              title: 'Show Email Address',
                              subtitle: 'Display your email on your profile',
                              value: _showEmail,
                              onChanged: (value) {
                                setState(() => _showEmail = value);
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 32),

                      // Security Tips
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.amber[50],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.amber[200]!),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                HeroIcon(
                                  HeroIcons.lightBulb,
                                  style: HeroIconStyle.solid,
                                  color: Colors.amber[700],
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  'Security Tips',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.amber[900],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _buildTip('Choose a security question with an answer only you know'),
                            _buildTip('Never share your security answer with anyone'),
                            _buildTip('You can change these settings anytime from your profile'),
                          ],
                        ),
                      ),

                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ),

            // Continue button
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                border: Border(
                  top: BorderSide(color: Colors.grey[200]!, width: 1),
                ),
              ),
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _handleContinue,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Continue',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required HeroIcons icon,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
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
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: HeroIcon(
                  icon,
                  style: HeroIconStyle.solid,
                  color: AppColors.secondary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          child,
        ],
      ),
    );
  }

  Widget _buildPrivacyToggle({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey[600],
                ),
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

  Widget _buildTip(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '• ',
            style: TextStyle(
              fontSize: 14,
              color: Colors.amber[900],
              fontWeight: FontWeight.bold,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: Colors.amber[900],
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String hint, HeroIcons icon) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.grey),
      prefixIcon: HeroIcon(
        icon,
        style: HeroIconStyle.outline,
        color: Colors.grey,
      ),
      filled: true,
      fillColor: Colors.grey[50],
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey[300]!),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.secondary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red, width: 2),
      ),
    );
  }
}
