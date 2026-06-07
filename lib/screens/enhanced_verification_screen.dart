import 'package:flutter/material.dart';
import '../services/verification_service.dart';
import '../constants/app_colors.dart';

class EnhancedVerificationScreen extends StatefulWidget {
  const EnhancedVerificationScreen({super.key});

  @override
  State<EnhancedVerificationScreen> createState() =>
      _EnhancedVerificationScreenState();
}

class _EnhancedVerificationScreenState
    extends State<EnhancedVerificationScreen> {
  final _verificationService = VerificationService();
  final _formKey = GlobalKey<FormState>();

  String _selectedType = 'bvn';
  bool _isLoading = false;

  final _bvnController = TextEditingController();
  final _bvnFirstNameController = TextEditingController();
  final _bvnLastNameController = TextEditingController();
  final _bvnPhoneController = TextEditingController();
  final _ninController = TextEditingController();
  final _ninFirstNameController = TextEditingController();
  final _ninLastNameController = TextEditingController();
  final _ninPhoneController = TextEditingController();
  final _cacController = TextEditingController();
  final _cacBusinessNameController = TextEditingController();
  String? _feedbackTitle;
  String? _feedbackMessage;
  bool? _feedbackSuccess;

  Map<String, bool> _verificationStatus = {
    'bvn': false,
    'nin': false,
    'cac': false,
  };

  static const _deepGreen = AppColors.secondary;
  static const _lightGreen = AppColors.primary;
  static const _sectionText = Colors.white;

  @override
  void initState() {
    super.initState();
    _loadVerificationStatus();
  }

  Future<void> _loadVerificationStatus() async {
    final bvnVerified = await _verificationService.isBVNVerified();
    final ninVerified = await _verificationService.isNINVerified();
    final cacVerified = await _verificationService.isCACVerified();

    setState(() {
      _verificationStatus = {
        'bvn': bvnVerified,
        'nin': ninVerified,
        'cac': cacVerified,
      };
    });
  }

  Future<void> _submitVerification() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      Map<String, dynamic> result;

      switch (_selectedType) {
        case 'bvn':
          result = await _verificationService.verifyBVN(
            _bvnController.text.trim(),
            firstName: _bvnFirstNameController.text.trim(),
            lastName: _bvnLastNameController.text.trim(),
            phoneNumber: _bvnPhoneController.text.trim(),
          );
          break;
        case 'nin':
          result = await _verificationService.verifyNIN(
            _ninController.text.trim(),
            firstName: _ninFirstNameController.text.trim(),
            lastName: _ninLastNameController.text.trim(),
            phoneNumber: _ninPhoneController.text.trim(),
          );
          break;
        case 'cac':
          result = await _verificationService.verifyCAC(
            _cacController.text.trim(),
            businessName: _cacBusinessNameController.text.trim(),
          );
          break;
        default:
          result = {'success': false, 'error': 'Invalid verification type'};
      }

      if (mounted) {
        if (result['success'] == true) {
          setState(() {
            _feedbackSuccess = true;
            _feedbackTitle = 'Verification matched';
            _feedbackMessage =
                result['message'] ??
                'The returned verification record matches the details you provided.';
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                result['message'] ?? 'Verification successful!',
                style: const TextStyle(color: _sectionText),
              ),
              backgroundColor: _deepGreen,
            ),
          );
          _loadVerificationStatus();
          _clearForm();
        } else {
          setState(() {
            _feedbackSuccess = false;
            _feedbackTitle = 'Verification did not match';
            _feedbackMessage =
                result['error'] ??
                'The returned verification record did not match the details you provided.';
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                result['error'] ?? 'Verification failed',
                style: const TextStyle(color: _sectionText),
              ),
              backgroundColor: _deepGreen,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _feedbackSuccess = false;
          _feedbackTitle = 'Verification could not be completed';
          _feedbackMessage = e.toString();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error: ${e.toString()}',
              style: const TextStyle(color: _sectionText),
            ),
            backgroundColor: _deepGreen,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _clearForm() {
    _bvnController.clear();
    _bvnFirstNameController.clear();
    _bvnLastNameController.clear();
    _bvnPhoneController.clear();
    _ninController.clear();
    _ninFirstNameController.clear();
    _ninLastNameController.clear();
    _ninPhoneController.clear();
    _cacController.clear();
    _cacBusinessNameController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: const ColorScheme.light(
          primary: _lightGreen,
          secondary: _deepGreen,
          surface: _deepGreen,
          onPrimary: _deepGreen,
          onSecondary: _lightGreen,
          onSurface: _sectionText,
          error: _lightGreen,
          onError: _deepGreen,
        ),
        inputDecorationTheme: _inputTheme(),
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: _lightGreen,
          selectionColor: _lightGreen.withOpacity(0.28),
          selectionHandleColor: _lightGreen,
        ),
      ),
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          elevation: 0,
          centerTitle: false,
          backgroundColor: AppColors.background,
          foregroundColor: _deepGreen,
          titleSpacing: 0,
          title: const Text(
            'Identity Verification',
            style: TextStyle(
              color: _deepGreen,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              letterSpacing: 0,
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(),
                  const SizedBox(height: 12),
                  _buildMatchNote(),
                  const SizedBox(height: 12),
                  _buildVerificationTypeSelector(),
                  const SizedBox(height: 12),
                  _buildVerificationForm(),
                  const SizedBox(height: 12),
                  _buildSubmitButton(),
                  if (_feedbackMessage != null) ...[
                    const SizedBox(height: 12),
                    _buildFeedbackCard(),
                  ],
                  const SizedBox(height: 12),
                  _buildVerificationStatusCard(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static InputDecorationTheme _inputTheme() {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: _lightGreen.withOpacity(0.45), width: 1),
    );

    return InputDecorationTheme(
      filled: true,
      fillColor: _deepGreen,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      labelStyle: TextStyle(
        color: _sectionText,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      hintStyle: TextStyle(color: _sectionText.withOpacity(0.62), fontSize: 12),
      helperStyle: TextStyle(color: _sectionText.withOpacity(0.72), fontSize: 10),
      counterStyle: TextStyle(color: _sectionText.withOpacity(0.72), fontSize: 10),
      errorStyle: const TextStyle(
        color: _sectionText,
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
      prefixIconColor: _sectionText,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: _lightGreen, width: 1.5),
      ),
      errorBorder: border.copyWith(
        borderSide: const BorderSide(color: _lightGreen, width: 1),
      ),
      focusedErrorBorder: border.copyWith(
        borderSide: const BorderSide(color: _lightGreen, width: 1.5),
      ),
    );
  }

  Widget _buildHeader() {
    final verifiedCount =
        _verificationStatus.values.where((verified) => verified).length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _deepGreen,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _lightGreen.withOpacity(0.55)),
        boxShadow: [
          BoxShadow(
            color: _lightGreen.withOpacity(0.12),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _lightGreen,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.verified_user_outlined,
                  color: _deepGreen,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Secure your Swopify profile',
                      style: TextStyle(
                        color: _sectionText,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Public users must verify BVN or NIN before listing or swapping. Business users must verify CAC before using B2B.',
                      style: TextStyle(
                        color: _sectionText.withOpacity(0.78),
                        fontSize: 11,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _buildHeaderMetric('$verifiedCount/3', 'completed'),
              const SizedBox(width: 8),
              _buildHeaderMetric(_selectedType.toUpperCase(), 'selected'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderMetric(String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: _lightGreen.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _lightGreen.withOpacity(0.34)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(
                color: _sectionText,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: _sectionText.withOpacity(0.72),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVerificationTypeSelector() {
    return _buildPanel(
      title: 'Verification type',
      trailing: 'Choose one',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _buildTypeChip('bvn', 'BVN', Icons.account_balance_outlined),
          _buildTypeChip('nin', 'NIN', Icons.badge_outlined),
          _buildTypeChip('cac', 'CAC', Icons.business_center_outlined),
        ],
      ),
    );
  }

  Widget _buildMatchNote() {
    return _buildPanel(
      title: 'Important verification note',
      trailing: 'Required match',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: _lightGreen,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.fact_check_outlined,
              color: _deepGreen,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Your verification number must return the same details you disclose here. BVN and NIN checks must match your first name, last name, and phone number. CAC checks must match the registered business name. If the returned record differs, verification will not be approved.',
              style: TextStyle(
                color: _sectionText.withOpacity(0.86),
                fontSize: 11,
                height: 1.45,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeChip(String type, String label, IconData icon) {
    final isSelected = _selectedType == type;
    final isVerified = _verificationStatus[type] ?? false;

    return InkWell(
      onTap: () => setState(() => _selectedType = type),
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? _lightGreen : _deepGreen,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: _lightGreen,
            width: isSelected ? 1.3 : 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isVerified ? Icons.check_circle : icon,
              size: 15,
              color: isSelected ? _deepGreen : _sectionText,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? _deepGreen : _sectionText,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVerificationForm() {
    switch (_selectedType) {
      case 'bvn':
        return _buildBVNForm();
      case 'nin':
        return _buildNINForm();
      case 'cac':
        return _buildCACForm();
      default:
        return const SizedBox();
    }
  }

  Widget _buildBVNForm() {
    return _buildPanel(
      title: 'Bank Verification Number',
      trailing: '11 digits',
      child: TextFormField(
        controller: _bvnController,
        keyboardType: TextInputType.number,
        maxLength: 11,
        style: const TextStyle(color: _sectionText, fontSize: 12),
        decoration: const InputDecoration(
          labelText: 'BVN',
          hintText: '12345678901',
          prefixIcon: Icon(Icons.account_balance_outlined),
        ),
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Please enter your BVN';
          }
          if (!_verificationService.validateBVN(value)) {
            return 'Invalid BVN format';
          }
          return null;
        },
      ),
      footer: Column(
        children: [
          const SizedBox(height: 10),
          _buildDisclosureNameFields(
            firstNameController: _bvnFirstNameController,
            lastNameController: _bvnLastNameController,
            phoneController: _bvnPhoneController,
          ),
        ],
      ),
    );
  }

  Widget _buildNINForm() {
    return _buildPanel(
      title: 'National Identity Number',
      trailing: '11 digits',
      child: TextFormField(
        controller: _ninController,
        keyboardType: TextInputType.number,
        maxLength: 11,
        style: const TextStyle(color: _sectionText, fontSize: 12),
        decoration: const InputDecoration(
          labelText: 'NIN',
          hintText: '12345678901',
          prefixIcon: Icon(Icons.badge_outlined),
        ),
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Please enter your NIN';
          }
          if (!_verificationService.validateNIN(value)) {
            return 'Invalid NIN format';
          }
          return null;
        },
      ),
      footer: Column(
        children: [
          const SizedBox(height: 10),
          _buildDisclosureNameFields(
            firstNameController: _ninFirstNameController,
            lastNameController: _ninLastNameController,
            phoneController: _ninPhoneController,
          ),
        ],
      ),
    );
  }

  Widget _buildCACForm() {
    return _buildPanel(
      title: 'Business Registration',
      trailing: 'RC, BN, IT, LLP',
      child: TextFormField(
        controller: _cacController,
        style: const TextStyle(color: _sectionText, fontSize: 12),
        decoration: const InputDecoration(
          labelText: 'CAC number',
          hintText: 'RC123456',
          prefixIcon: Icon(Icons.business_center_outlined),
        ),
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Please enter your CAC number';
          }
          if (!_verificationService.validateCAC(value)) {
            return 'Invalid CAC format';
          }
          return null;
        },
      ),
      footer: Column(
        children: [
          const SizedBox(height: 10),
          _buildRequiredTextField(
            controller: _cacBusinessNameController,
            labelText: 'Registered business name',
            hintText: 'As shown on CAC record',
            icon: Icons.apartment_outlined,
            validatorMessage: 'Please enter the registered business name',
          ),
        ],
      ),
    );
  }

  Widget _buildDisclosureNameFields({
    required TextEditingController firstNameController,
    required TextEditingController lastNameController,
    required TextEditingController phoneController,
  }) {
    return Column(
      children: [
        _buildRequiredTextField(
          controller: firstNameController,
          labelText: 'First name',
          hintText: 'As returned by verification',
          icon: Icons.person_outline,
          validatorMessage: 'Please enter your first name',
        ),
        const SizedBox(height: 10),
        _buildRequiredTextField(
          controller: lastNameController,
          labelText: 'Last name',
          hintText: 'As returned by verification',
          icon: Icons.person_outline,
          validatorMessage: 'Please enter your last name',
        ),
        const SizedBox(height: 10),
        _buildRequiredTextField(
          controller: phoneController,
          labelText: 'Phone number',
          hintText: '+2348012345678',
          icon: Icons.phone_iphone_outlined,
          keyboardType: TextInputType.phone,
          validatorMessage: 'Please enter your phone number',
          extraValidator: (value) {
            if (!_verificationService.validatePhoneNumber(value ?? '')) {
              return 'Use +234XXXXXXXXXX';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildRequiredTextField({
    required TextEditingController controller,
    required String labelText,
    required String hintText,
    required IconData icon,
    required String validatorMessage,
    TextInputType? keyboardType,
    String? Function(String?)? extraValidator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization:
          keyboardType == TextInputType.phone
              ? TextCapitalization.none
              : TextCapitalization.words,
      style: const TextStyle(color: _sectionText, fontSize: 12),
      decoration: InputDecoration(
        labelText: labelText,
        hintText: hintText,
        prefixIcon: Icon(icon),
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return validatorMessage;
        }
        return extraValidator?.call(value);
      },
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      height: 46,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _submitVerification,
        style: ElevatedButton.styleFrom(
          backgroundColor: _lightGreen,
          disabledBackgroundColor: _lightGreen.withOpacity(0.38),
          foregroundColor: _deepGreen,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: _lightGreen),
          ),
        ),
        child:
            _isLoading
                ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(_deepGreen),
                  ),
                )
                : const Text(
                  'Verify Identity',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: _deepGreen,
                  ),
                ),
      ),
    );
  }

  Widget _buildVerificationStatusCard() {
    return _buildPanel(
      title: 'Verification status',
      trailing: 'Live profile',
      child: Column(
        children: [
          _buildStatusItem('BVN', _verificationStatus['bvn'] ?? false),
          _buildStatusItem('NIN', _verificationStatus['nin'] ?? false),
          _buildStatusItem('CAC', _verificationStatus['cac'] ?? false),
        ],
      ),
    );
  }

  Widget _buildFeedbackCard() {
    final isSuccess = _feedbackSuccess == true;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _deepGreen,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _lightGreen.withOpacity(isSuccess ? 0.7 : 0.42),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isSuccess
                ? Icons.verified_outlined
                : Icons.report_problem_outlined,
            color: _sectionText,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _feedbackTitle ?? 'Verification feedback',
                  style: const TextStyle(
                    color: _sectionText,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _feedbackMessage ?? '',
                  style: TextStyle(
                    color: _sectionText.withOpacity(0.78),
                    fontSize: 11,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusItem(String label, bool isVerified) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: _lightGreen.withOpacity(isVerified ? 0.16 : 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _lightGreen.withOpacity(0.28)),
      ),
      child: Row(
        children: [
          Icon(
            isVerified ? Icons.verified_outlined : Icons.radio_button_unchecked,
            color: _sectionText,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: _sectionText,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            isVerified ? 'Verified' : 'Pending',
            style: TextStyle(
              color: _sectionText.withOpacity(isVerified ? 1 : 0.72),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPanel({
    required String title,
    required String trailing,
    required Widget child,
    Widget? footer,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _deepGreen,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _lightGreen.withOpacity(0.42)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: _sectionText,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _lightGreen.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: _lightGreen.withOpacity(0.28)),
                ),
                child: Text(
                  trailing,
                  style: TextStyle(
                    color: _sectionText.withOpacity(0.82),
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
          if (footer != null) footer,
        ],
      ),
    );
  }

  @override
  void dispose() {
    _bvnController.dispose();
    _bvnFirstNameController.dispose();
    _bvnLastNameController.dispose();
    _bvnPhoneController.dispose();
    _ninController.dispose();
    _ninFirstNameController.dispose();
    _ninLastNameController.dispose();
    _ninPhoneController.dispose();
    _cacController.dispose();
    _cacBusinessNameController.dispose();
    super.dispose();
  }
}
