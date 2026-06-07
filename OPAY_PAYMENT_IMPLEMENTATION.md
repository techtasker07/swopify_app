# Opay Payment System Implementation

## Overview
This document describes the mock Opay payment system implementation for Trade Coin purchases and sales in the Swopify app.

## Components

### 1. OpayPaymentService (`lib/services/opay_payment_service.dart`)
A mock payment service that simulates the Opay payment gateway.

**Features:**
- Payment initialization with transaction reference generation
- Payment verification (95% success rate in mock mode)
- Refund processing
- Multiple payment methods support
- Secure transaction handling

**Payment Methods Available:**
1. **Opay Wallet** - Pay with Opay wallet balance
2. **Bank Card** - Debit/Credit card payments
3. **Bank Transfer** - Direct bank account transfers
4. **USSD** - USSD code payments

**Key Methods:**
```dart
// Initialize a payment
Future<String> initializePayment({
  required double amount,
  required String userId,
  required String description,
  String? email,
  String? phoneNumber,
})

// Verify payment status
Future<PaymentVerificationResult> verifyPayment(String reference)

// Process complete payment flow
Future<PaymentResult> processPayment({
  required double amount,
  required String userId,
  required String description,
  required PaymentMethod paymentMethod,
})
```

### 2. OpayPaymentDialog (`lib/widgets/opay_payment_dialog.dart`)
A beautiful, user-friendly payment dialog widget.

**Features:**
- Clean, modern UI with Opay branding
- Payment method selection
- Real-time amount display
- Processing animation
- Success/failure feedback
- Security indicators

**Usage:**
```dart
showDialog(
  context: context,
  builder: (context) => OpayPaymentDialog(
    amount: 5000.0,
    userId: userId,
    description: 'Purchase 100 STC Trade Coins',
    onPaymentComplete: (result) {
      if (result.success) {
        // Handle successful payment
      } else {
        // Handle failed payment
      }
    },
  ),
);
```

### 3. Trade Coin Marketplace Integration
Updated `trade_coin_marketplace_screen.dart` to integrate Opay payments.

**Buy Flow:**
1. User selects coin type and amount
2. Opay payment dialog opens
3. User selects payment method
4. Payment is processed
5. On success, Trade Coins are added to wallet
6. Success dialog shows transaction details

**Sell Flow:**
1. User selects coin type and amount to sell
2. System verifies user has sufficient balance
3. Trade Coins are deducted
4. Payout is initiated to user's Opay account
5. Success dialog shows payout details
6. Funds transferred within 24-48 hours

## Payment Flow Diagram

### Buy Trade Coins
```
User → Select Coin Type → Enter Amount → Opay Payment Dialog
  ↓
Select Payment Method → Process Payment → Verify Payment
  ↓
Success → Add Trade Coins → Show Success Dialog
  ↓
Failed → Show Error → Retry Option
```

### Sell Trade Coins
```
User → Select Coin Type → Enter Amount → Verify Balance
  ↓
Sufficient Balance → Process Sale → Deduct Trade Coins
  ↓
Initiate Payout → Show Success Dialog → Transfer to Opay Account
  ↓
Insufficient Balance → Show Error
```

## Security Features

1. **Transaction References**: Unique reference for each transaction
2. **Payment Verification**: Two-step verification process
3. **Secure Processing**: 256-bit encryption (simulated)
4. **Error Handling**: Comprehensive error handling and user feedback
5. **Refund Support**: Built-in refund processing capability

## Mock vs Production

### Current Implementation (Mock)
- Simulated API calls with delays
- 95% success rate for testing
- No actual money transfer
- Instant verification

### Production Requirements
To integrate with real Opay API:

1. **Get Opay Credentials**
   - Merchant ID
   - API Key
   - Secret Key

2. **Update OpayPaymentService**
   - Replace mock methods with actual API calls
   - Use Opay SDK or REST API
   - Implement webhook handlers

3. **Environment Configuration**
   ```dart
   // .env file
   OPAY_MERCHANT_ID=your_merchant_id
   OPAY_API_KEY=your_api_key
   OPAY_SECRET_KEY=your_secret_key
   OPAY_BASE_URL=https://api.opay.com
   ```

4. **Webhook Setup**
   - Create endpoint for payment notifications
   - Verify webhook signatures
   - Handle payment status updates

## Testing

### Test Scenarios

1. **Successful Purchase**
   - Select any coin type
   - Choose payment method
   - Payment should succeed (95% chance)
   - Trade Coins added to wallet

2. **Failed Purchase**
   - Select any coin type
   - Choose payment method
   - Payment may fail (5% chance)
   - Error message displayed

3. **Successful Sale**
   - Ensure sufficient Trade Coin balance
   - Select coin type and amount
   - Sale should complete
   - Payout initiated

4. **Insufficient Balance Sale**
   - Try to sell more than available
   - Error should be shown

### Test Payment Methods
All payment methods are functional in mock mode:
- ✅ Opay Wallet
- ✅ Bank Card
- ✅ Bank Transfer
- ✅ USSD

## UI/UX Features

### Payment Dialog
- **Header**: Opay branding with gradient
- **Amount Display**: Large, clear amount with description
- **Payment Methods**: Card-based selection with icons
- **Processing State**: Loading animation with security message
- **Success State**: Confirmation with transaction details

### Success Dialogs
- **Buy Success**: Shows coin type, amount, and reference
- **Sell Success**: Shows payout amount and transfer timeline

### Error Handling
- Clear error messages
- Retry options
- User-friendly language

## Future Enhancements

1. **Payment History**
   - View all Opay transactions
   - Download receipts
   - Track refunds

2. **Saved Payment Methods**
   - Save preferred payment method
   - Quick checkout option

3. **Promotional Offers**
   - Discount codes
   - Cashback rewards
   - First-time buyer bonuses

4. **Multi-Currency Support**
   - Support for USD, EUR, etc.
   - Real-time exchange rates

5. **Recurring Payments**
   - Auto-buy Trade Coins
   - Subscription plans

## Support

For issues or questions:
- Check transaction reference in success dialog
- Contact support with reference number
- Refunds processed within 5-7 business days

## API Reference

### Payment Models

```dart
class PaymentResult {
  final bool success;
  final String reference;
  final double amount;
  final String message;
  final DateTime transactionDate;
}

class PaymentMethod {
  final String id;
  final String name;
  final String icon;
  final String description;
}

enum PaymentStatus {
  pending,
  success,
  failed,
  cancelled,
}
```

## Conclusion

The Opay payment system provides a seamless, secure way for users to purchase and sell Trade Coins. The mock implementation allows for thorough testing before production deployment.
