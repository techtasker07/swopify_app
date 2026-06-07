import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({Key? key}) : super(key: key);

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _answerController = TextEditingController();
  
  String? _securityQuestion;
  String? _tempPassword;
  bool _isLoading = false;
  int _step = 1; // 1: Email, 2: Security Question, 3: Show Temp Password

  @override
  void dispose() {
    _emailController.dispose();
    _answerController.dispose();
    super.dispose();
  }

  Future<void> _verifyEmail() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      // Get user's security question
      final response = await Supabase.instance.client
          .from('profiles')
          .select('security_question_id, security_questions(question)')
          .eq('id', (await Supabase.instance.client
              .from('auth.users')
              .select('id')
              .eq('email', _emailController.text.trim())
              .single())['id'])
          .single();

      if (response['security_question_id'] == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No security question set for this account'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      setState(() {
        _securityQuestion = response['security_questions']['question'];
        _step = 2;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyAnswerAndGenerate() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final response = await Supabase.instance.client.rpc(
        'verify_security_answer_and_generate_token',
        params: {
          'p_email': _emailController.text.trim(),
          'p_answer': _answerController.text.trim(),
        },
      );

      if (response[0]['success'] == true) {
        setState(() {
          _tempPassword = response[0]['temp_password'];
          _step = 3;
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response[0]['message'] ?? 'Verification failed'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _copyToClipboard() {
    Clipboard.setData(ClipboardData(text: _tempPassword!));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Temporary password copied to clipboard'),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Forgot Password'),
        backgroundColor: const Color(0xFF2C3E50),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),
              Icon(
                Icons.lock_reset,
                size: 80,
                color: const Color(0xFF2C3E50),
              ),
              const SizedBox(height: 30),
              
              if (_step == 1) ..._buildEmailStep(),
              if (_step == 2) ..._buildSecurityQuestionStep(),
              if (_step == 3) ..._buildTempPasswordStep(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildEmailStep() {
    return [
      const Text(
        'Enter Your Email',
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Color(0xFF2C3E50),
        ),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 10),
      const Text(
        'We\'ll verify your identity with your security question',
        style: TextStyle(fontSize: 14, color: Colors.grey),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 30),
      TextFormField(
        controller: _emailController,
        keyboardType: TextInputType.emailAddress,
        decoration: InputDecoration(
          labelText: 'Email',
          prefixIcon: const Icon(Icons.email),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Please enter your email';
          }
          if (!value.contains('@')) {
            return 'Please enter a valid email';
          }
          return null;
        },
      ),
      const SizedBox(height: 30),
      ElevatedButton(
        onPressed: _isLoading ? null : _verifyEmail,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF2C3E50),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: _isLoading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : const Text(
                'Continue',
                style: TextStyle(fontSize: 16, color: Colors.white),
              ),
      ),
    ];
  }

  List<Widget> _buildSecurityQuestionStep() {
    return [
      const Text(
        'Answer Security Question',
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Color(0xFF2C3E50),
        ),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 30),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          _securityQuestion ?? '',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
          textAlign: TextAlign.center,
        ),
      ),
      const SizedBox(height: 20),
      TextFormField(
        controller: _answerController,
        decoration: InputDecoration(
          labelText: 'Your Answer',
          prefixIcon: const Icon(Icons.question_answer),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Please enter your answer';
          }
          return null;
        },
      ),
      const SizedBox(height: 30),
      ElevatedButton(
        onPressed: _isLoading ? null : _verifyAnswerAndGenerate,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF2C3E50),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: _isLoading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : const Text(
                'Verify & Generate Password',
                style: TextStyle(fontSize: 16, color: Colors.white),
              ),
      ),
    ];
  }

  List<Widget> _buildTempPasswordStep() {
    return [
      const Icon(
        Icons.check_circle,
        size: 80,
        color: Colors.green,
      ),
      const SizedBox(height: 20),
      const Text(
        'Temporary Password Generated!',
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Color(0xFF2C3E50),
        ),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 30),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.green[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.green, width: 2),
        ),
        child: Column(
          children: [
            const Text(
              'Your Temporary Password:',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 10),
            SelectableText(
              _tempPassword ?? '',
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                letterSpacing: 4,
                color: Color(0xFF2C3E50),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 15),
            ElevatedButton.icon(
              onPressed: _copyToClipboard,
              icon: const Icon(Icons.copy),
              label: const Text('Copy Password'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.orange[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.orange, width: 1),
        ),
        child: Column(
          children: const [
            Icon(Icons.info_outline, color: Colors.orange),
            SizedBox(height: 10),
            Text(
              'Important Information:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            SizedBox(height: 8),
            Text(
              '• This password expires in 12 hours\n'
              '• Use it to login to your account\n'
              '• Change your password from Settings immediately\n'
              '• This password can only be used once',
              style: TextStyle(fontSize: 14),
            ),
          ],
        ),
      ),
      const SizedBox(height: 30),
      ElevatedButton(
        onPressed: () {
          Navigator.of(context).pop();
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF2C3E50),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: const Text(
          'Go to Login',
          style: TextStyle(fontSize: 16, color: Colors.white),
        ),
      ),
    ];
  }
}
