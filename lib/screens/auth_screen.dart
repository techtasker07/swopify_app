import 'dart:ui';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLogin = true;
  bool _isLoading = false;
  bool _showPassword = false;
  bool _showConfirmPassword = false;
  bool _remember = true;

  @override
  void initState() {
    super.initState();
    _loadCredentials();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _displayNameController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _loadCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final remember = prefs.getBool('remember') ?? false;
    setState(() {
      _emailController.text = prefs.getString('lastEmail') ?? '';
      if (remember) {
        _remember = true;
        _passwordController.text = prefs.getString('password') ?? '';
      }
    });
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final supabase = Supabase.instance.client;

      if (_isLogin) {
        // Try regular login first
        try {
          await supabase.auth.signInWithPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
        } catch (e) {
          // If regular login fails, try temp password login
          final tempLoginResult = await supabase.rpc(
            'login_with_temp_password',
            params: {
              'p_email': _emailController.text.trim(),
              'p_temp_password': _passwordController.text,
            },
          );

          if (tempLoginResult[0]['success'] == true) {
            // Temp password is valid, sign in the user
            final userId = tempLoginResult[0]['user_id'];
            
            // Show message to change password
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Logged in with temporary password. Please change your password from Settings.'),
                  backgroundColor: Colors.orange,
                  duration: Duration(seconds: 5),
                ),
              );
            }
          } else {
            // Both regular and temp password failed
            throw e;
          }
        }
      } else {
        // For registration, pass display_name in user metadata
        // The database trigger will automatically create the profile
        final response = await supabase.auth.signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          data: {'display_name': _displayNameController.text.trim()},
        );

        if (response.user == null) {
          throw Exception('Registration failed. Please try again.');
        }

        // For new registrations, redirect to KYC flow
        if (mounted) {
          context.go('/kyc/user-type');
          return;
        }
      }

      final currentUser = Supabase.instance.client.auth.currentUser;
      if (currentUser != null && mounted) {
        // Save last email used
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('lastEmail', _emailController.text.trim());

        // Save credentials if remember is checked for login
        if (_isLogin) {
          if (_remember) {
            await prefs.setBool('remember', true);
            await prefs.setString('email', _emailController.text);
            await prefs.setString('password', _passwordController.text);
          } else {
            await prefs.setBool('remember', false);
            await prefs.remove('email');
            await prefs.remove('password');
          }
        }
        // Navigate directly to dashboard
        context.go('/dashboard');
      }
    } catch (e) {
      if (!mounted) return;

      String errorMessage = 'Authentication failed';

      // Handle specific error cases
      if (e.toString().contains('Invalid login credentials')) {
        errorMessage = 'Invalid email or password';
      } else if (e.toString().contains('User already registered')) {
        errorMessage = 'An account with this email already exists';
      } else if (e.toString().contains('Password should be at least')) {
        errorMessage = 'Password must be at least 6 characters long';
      } else if (e.toString().contains('Invalid email')) {
        errorMessage = 'Please enter a valid email address';
      } else if (e.toString().contains('duplicate key value')) {
        errorMessage = 'An account with this email already exists';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 4),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 768;

    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: Theme.of(context).textTheme.copyWith(
          displayLarge: TextStyle(fontFamily: 'Roboto'),
          displayMedium: TextStyle(fontFamily: 'Roboto'),
          displaySmall: TextStyle(fontFamily: 'Roboto'),
          headlineLarge: TextStyle(fontFamily: 'Roboto'),
          headlineMedium: TextStyle(fontFamily: 'Roboto'),
          headlineSmall: TextStyle(fontFamily: 'Roboto'),
          titleLarge: TextStyle(fontFamily: 'Roboto'),
          titleMedium: TextStyle(fontFamily: 'Roboto'),
          titleSmall: TextStyle(fontFamily: 'Roboto'),
          bodyLarge: TextStyle(fontFamily: 'Roboto'),
          bodyMedium: TextStyle(fontFamily: 'Roboto'),
          bodySmall: TextStyle(fontFamily: 'Roboto'),
          labelLarge: TextStyle(
            fontFamily: 'Roboto',
            fontWeight: FontWeight.w300,
          ),
          labelMedium: TextStyle(
            fontFamily: 'Roboto',
            fontWeight: FontWeight.w300,
          ),
          labelSmall: TextStyle(
            fontFamily: 'Roboto',
            fontWeight: FontWeight.w300,
          ),
        ),
      ),
      child: Scaffold(
        body:
            isMobile
                ? _MobileAuthView(
                  form: _buildForm(context),
                  switcher: _Switcher(
                    isLogin: _isLogin,
                    onLogin: () => setState(() => _isLogin = true),
                    onRegister: () => setState(() => _isLogin = false),
                  ),
                )
                : _DesktopAuthView(
                  left: const _BrandPanel(),
                  formCard: _FormCard(
                    child: Column(
                      children: [
                        _Switcher(
                          isLogin: _isLogin,
                          onLogin: () => setState(() => _isLogin = true),
                          onRegister: () => setState(() => _isLogin = false),
                        ),
                        const SizedBox(height: 16),
                        _buildForm(context),
                      ],
                    ),
                  ),
                ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Heading like the screenshot
          Align(
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isLogin ? 'Welcome Back' : 'Create Your Account',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Roboto',
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _isLogin
                      ? 'Sign in to your Swopify account'
                      : 'Join our community of traders and start exchanging',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontFamily: 'Roboto',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (!_isLogin) ...[
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Full Name',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.black87,
                  fontFamily: 'Roboto',
                ),
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _displayNameController,
              style: const TextStyle(color: Colors.black87),
              decoration: _inputDecoration('John Doe', Icons.person),
              validator: (v) {
                if (v?.isEmpty ?? true) return 'Please enter your full name';
                if (v!.trim().split(' ').length < 2) {
                  return 'Please enter your first and last name';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
          ],

          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Email Address',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
                fontFamily: 'Roboto',
              ),
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            style: const TextStyle(color: Colors.black87),
            decoration: _inputDecoration('john.doe@example.com', Icons.email),
            validator: (v) {
              if (v?.isEmpty ?? true) return 'Please enter your email address';
              final ok = RegExp(
                r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
              ).hasMatch(v!);
              return ok ? null : 'Please enter a valid email address';
            },
          ),
          const SizedBox(height: 12),

          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Password',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
                fontFamily: 'Roboto',
              ),
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _passwordController,
            obscureText: !_showPassword,
            style: const TextStyle(color: Colors.black87),
            decoration: _inputDecoration(
              '••••••••',
              Icons.lock,
              trailing: IconButton(
                icon: Icon(
                  _showPassword ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: () => setState(() => _showPassword = !_showPassword),
              ),
            ),
            validator: (v) {
              if (v?.isEmpty ?? true) return 'Please enter a password';
              if (!_isLogin && v!.length < 8) {
                return 'Password must be at least 8 characters';
              }
              if (!_isLogin &&
                  !RegExp(r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)').hasMatch(v!)) {
                return 'Password must contain uppercase, lowercase, and number';
              }
              return null;
            },
          ),

          if (!_isLogin) ...[
            const SizedBox(height: 12),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Confirm Password',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.black87,
                  fontFamily: 'Roboto',
                ),
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _confirmPasswordController,
              obscureText: !_showConfirmPassword,
              style: const TextStyle(color: Colors.black87),
              decoration: _inputDecoration(
                '••••••••',
                Icons.lock,
                trailing: IconButton(
                  icon: Icon(
                    _showConfirmPassword
                        ? Icons.visibility_off
                        : Icons.visibility,
                  ),
                  onPressed:
                      () => setState(
                        () => _showConfirmPassword = !_showConfirmPassword,
                      ),
                ),
              ),
              validator: (v) {
                if (v?.isEmpty ?? true) return 'Please confirm your password';
                if (v != _passwordController.text) {
                  return 'Passwords do not match';
                }
                return null;
              },
            ),
          ],

          const SizedBox(height: 10),
          if (_isLogin)
            Row(
              children: [
                Checkbox(
                  value: _remember,
                  onChanged: (v) => setState(() => _remember = v ?? true),
                  visualDensity: VisualDensity.compact,
                ),
                const Text(
                  'Remember me',
                  style: TextStyle(fontSize: 12, fontFamily: 'Roboto'),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    context.push('/forgot-password');
                  },
                  child: const Text(
                    'Forgot password?',
                    style: TextStyle(fontSize: 12, fontFamily: 'Roboto'),
                  ),
                ),
              ],
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: true,
                    onChanged: (_) {},
                    visualDensity: VisualDensity.compact,
                  ),
                  const Expanded(
                    child: Text(
                      'By creating an account, you agree to our Terms of Service and Privacy Policy. You confirm that you are at least 18 years old.',
                      style: TextStyle(
                        fontSize: 10,
                        fontFamily: 'Roboto',
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: _GradientButton(
              onPressed: _isLoading ? null : _submitForm,
              child:
                  _isLoading
                      ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                      : Text(
                        _isLogin ? 'Sign In' : 'Create Account',
                        style: const TextStyle(
                          fontSize: 13,
                          fontFamily: 'Roboto',
                        ),
                      ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(
    String hint,
    IconData icon, {
    Widget? trailing,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.grey),
      prefixIcon: Icon(icon, color: Colors.grey),
      suffixIcon: trailing,
      filled: true,
      fillColor: const Color(0xFFF3F4F6),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.secondary),
      ),
    );
  }
}

/* ------------------------------ Desktop view ------------------------------ */

class _DesktopAuthView extends StatelessWidget {
  const _DesktopAuthView({required this.left, required this.formCard});
  final Widget left;
  final Widget formCard;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Left gradient panel
        const Expanded(child: _BrandPanel()),
        // Right form area
        Expanded(
          child: Container(
            color: Colors.grey[50],
            child: Center(
              child: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: formCard,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/* -------------------------------- Mobile UI -------------------------------- */

class _MobileAuthView extends StatelessWidget {
  const _MobileAuthView({required this.form, required this.switcher});
  final Widget form;
  final Widget switcher;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.secondary,
            AppColors.secondaryDark,
            AppColors.secondaryDark,
          ],
        ),
      ),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 18,
                  ),
                  child: Column(
                    children: [
                      const _LogoTitle(),
                      const SizedBox(height: 18),
                      // Welcome Text
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              'Welcome to the Future of Bartering',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                fontFamily: 'Roboto',
                              ),
                              textAlign: TextAlign.center,
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Join thousands of users exchanging goods and services securely within communities. Build trust, earn rewards, and trade smart.',
                              style: TextStyle(
                                fontSize: 10,
                                color: Color(0xFFBFDBFE),
                                height: 1.8,
                                fontFamily: 'Roboto',
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      // Stat pills (two rows)
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        physics: const NeverScrollableScrollPhysics(),
                        childAspectRatio: 2.2,
                        children: const [
                          _FrostStat(number: '50K+', label: 'Active Users'),
                          _FrostStat(
                            number: '200K+',
                            label: 'Trades Completed',
                          ),
                          _FrostStat(number: '4.8★', label: 'Average Rating'),
                          _FrostStat(number: '100%', label: 'Secure'),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _FormCard(
                        child: Column(
                          children: [
                            switcher,
                            const SizedBox(height: 16),
                            form,
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/* ------------------------------- Shared bits ------------------------------- */

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.secondary,
            AppColors.secondaryDark,
            AppColors.secondaryDark,
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 48.0),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                _LogoTitle(),
                SizedBox(height: 36),
                Text(
                  'Welcome to the Future of Bartering',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    fontFamily: 'Roboto',
                  ),
                ),
                SizedBox(height: 12),
                Text(
                  'Join thousands of users exchanging goods and services securely within communities. '
                  'Build trust, earn rewards, and trade smart.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.6,
                    color: Color(0xFFE0F2FE),
                    fontFamily: 'Roboto',
                  ),
                ),
                SizedBox(height: 28),
                _StatGrid(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LogoTitle extends StatelessWidget {
  const _LogoTitle();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.18),
            borderRadius: BorderRadius.circular(16),
          ),
          child: ClipOval(
            child: Image.asset(
              'assets/icons/swopify.png',
              width: 28,
              height: 28,
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text(
              'Swopify',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                fontFamily: 'Roboto',
              ),
            ),
            Text(
              'Trade with Trust',
              style: TextStyle(
                fontSize: 12,
                color: Color(0xFFBFDBFE),
                fontFamily: 'Roboto',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatGrid extends StatelessWidget {
  const _StatGrid();

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.8,
      children: const [
        _FrostStat(number: '50K+', label: 'Active Users'),
        _FrostStat(number: '200K+', label: 'Trades Completed'),
        _FrostStat(number: '4.8★', label: 'Average Rating'),
        _FrostStat(number: '100%', label: 'Secure'),
      ],
    );
  }
}

class _FrostStat extends StatelessWidget {
  const _FrostStat({required this.number, required this.label});
  final String number;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.white.withOpacity(0.20),
                Colors.white.withOpacity(0.08),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: Colors.white.withOpacity(0.25)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                number,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  fontFamily: 'Roboto',
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFFBFDBFE),
                  fontFamily: 'Roboto',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormCard extends StatelessWidget {
  const _FormCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _Switcher extends StatelessWidget {
  const _Switcher({
    required this.isLogin,
    required this.onLogin,
    required this.onRegister,
  });
  final bool isLogin;
  final VoidCallback onLogin;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SwitchTab(
              label: 'Sign In',
              active: isLogin,
              onTap: onLogin,
            ),
          ),
          Expanded(
            child: _SwitchTab(
              label: 'Sign Up',
              active: !isLogin,
              onTap: onRegister,
            ),
          ),
        ],
      ),
    );
  }
}

class _SwitchTab extends StatelessWidget {
  const _SwitchTab({
    required this.label,
    required this.active,
    required this.onTap,
  });
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          boxShadow:
              active
                  ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                  : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: active ? Colors.black : Colors.grey[700],
            fontFamily: 'Roboto',
          ),
        ),
      ),
    );
  }
}

class _GradientButton extends StatelessWidget {
  const _GradientButton({required this.onPressed, required this.child});
  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient:
            enabled
                ? const LinearGradient(
                  colors: [AppColors.secondary, AppColors.secondaryDark],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                )
                : LinearGradient(
                  colors: [Colors.grey[200]!, Colors.grey[200]!],
                ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
        child: child,
      ),
    );
  }
}
