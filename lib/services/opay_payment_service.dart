import 'dart:async';
import 'dart:math';

/// Mock Opay Payment Service
/// This simulates the Opay payment gateway for Trade Coin transactions
class OpayPaymentService {
  static final OpayPaymentService _instance = OpayPaymentService._internal();
  factory OpayPaymentService() => _instance;
  OpayPaymentService._internal();

  final Random _random = Random();

  /// Initialize a payment transaction
  /// Returns a transaction reference
  Future<String> initializePayment({
    required double amount,
    required String userId,
    required String description,
    String? email,
    String? phoneNumber,
  }) async {
    // Simulate API call delay
    await Future.delayed(const Duration(milliseconds: 500));

    // Generate mock transaction reference
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final randomSuffix = _random.nextInt(9999).toString().padLeft(4, '0');
    final reference = 'OPAY_${timestamp}_$randomSuffix';

    return reference;
  }

  /// Verify a payment transaction
  /// Returns payment status and details
  Future<PaymentVerificationResult> verifyPayment(String reference) async {
    // Simulate API call delay
    await Future.delayed(const Duration(milliseconds: 800));

    // Mock verification - 95% success rate
    final isSuccessful = _random.nextDouble() > 0.05;

    return PaymentVerificationResult(
      reference: reference,
      status: isSuccessful ? PaymentStatus.success : PaymentStatus.failed,
      amount: 0, // Will be set by caller
      transactionDate: DateTime.now(),
      message: isSuccessful 
          ? 'Payment completed successfully' 
          : 'Payment failed. Please try again.',
    );
  }

  /// Process a refund
  Future<RefundResult> processRefund({
    required String reference,
    required double amount,
    String? reason,
  }) async {
    // Simulate API call delay
    await Future.delayed(const Duration(milliseconds: 1000));

    // Mock refund - always successful in test mode
    return RefundResult(
      success: true,
      refundReference: 'REFUND_${reference}_${DateTime.now().millisecondsSinceEpoch}',
      message: 'Refund processed successfully',
      refundDate: DateTime.now(),
    );
  }

  /// Get payment methods available
  List<PaymentMethod> getAvailablePaymentMethods() {
    return [
      PaymentMethod(
        id: 'opay_wallet',
        name: 'Opay Wallet',
        icon: 'wallet',
        description: 'Pay with your Opay wallet balance',
      ),
      PaymentMethod(
        id: 'bank_card',
        name: 'Bank Card',
        icon: 'credit_card',
        description: 'Pay with your debit/credit card',
      ),
      PaymentMethod(
        id: 'bank_transfer',
        name: 'Bank Transfer',
        icon: 'account_balance',
        description: 'Transfer from your bank account',
      ),
      PaymentMethod(
        id: 'ussd',
        name: 'USSD',
        icon: 'phone',
        description: 'Pay using USSD code',
      ),
    ];
  }

  /// Simulate payment processing with UI
  Future<PaymentResult> processPayment({
    required double amount,
    required String userId,
    required String description,
    required PaymentMethod paymentMethod,
  }) async {
    // Initialize payment
    final reference = await initializePayment(
      amount: amount,
      userId: userId,
      description: description,
    );

    // Simulate payment processing time
    await Future.delayed(const Duration(seconds: 2));

    // Verify payment
    final verification = await verifyPayment(reference);

    return PaymentResult(
      success: verification.status == PaymentStatus.success,
      reference: reference,
      amount: amount,
      message: verification.message,
      transactionDate: verification.transactionDate,
    );
  }
}

/// Payment verification result
class PaymentVerificationResult {
  final String reference;
  final PaymentStatus status;
  final double amount;
  final DateTime transactionDate;
  final String message;

  PaymentVerificationResult({
    required this.reference,
    required this.status,
    required this.amount,
    required this.transactionDate,
    required this.message,
  });
}

/// Payment result
class PaymentResult {
  final bool success;
  final String reference;
  final double amount;
  final String message;
  final DateTime transactionDate;

  PaymentResult({
    required this.success,
    required this.reference,
    required this.amount,
    required this.message,
    required this.transactionDate,
  });
}

/// Refund result
class RefundResult {
  final bool success;
  final String refundReference;
  final String message;
  final DateTime refundDate;

  RefundResult({
    required this.success,
    required this.refundReference,
    required this.message,
    required this.refundDate,
  });
}

/// Payment status enum
enum PaymentStatus {
  pending,
  success,
  failed,
  cancelled,
}

/// Payment method model
class PaymentMethod {
  final String id;
  final String name;
  final String icon;
  final String description;

  PaymentMethod({
    required this.id,
    required this.name,
    required this.icon,
    required this.description,
  });
}
