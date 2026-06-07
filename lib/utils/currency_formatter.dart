import 'package:intl/intl.dart';

/// Currency utilities for Nigerian Naira (NGN)
class CurrencyFormatter {
  static const String currencySymbol = '₦';
  static const String currencyCode = 'NGN';
  
  /// Format a number as Nigerian Naira with thousand/million separators and no decimals
  static String formatNaira(dynamic amount) {
    if (amount == null) return '${currencySymbol}0';
    
    final numAmount = amount is String ? double.tryParse(amount) ?? 0 : amount.toDouble();
    
    // Create formatter with thousand separators and no decimals
    final formatter = NumberFormat('#,###', 'en_US');
    final formattedAmount = formatter.format(numAmount.round());
    
    return '$currencySymbol$formattedAmount';
  }
  
  /// Format a number as Nigerian Naira in compact form (e.g., ₦1.5M)
  static String formatNairaCompact(dynamic amount) {
    if (amount == null) return '${currencySymbol}0';
    
    final numAmount = amount is String ? double.tryParse(amount) ?? 0 : amount.toDouble();
    
    if (numAmount >= 1000000000) {
      return '$currencySymbol${(numAmount / 1000000000).toStringAsFixed(1)}B';
    } else if (numAmount >= 1000000) {
      return '$currencySymbol${(numAmount / 1000000).toStringAsFixed(1)}M';
    } else if (numAmount >= 1000) {
      return '$currencySymbol${(numAmount / 1000).toStringAsFixed(1)}K';
    }
    
    return formatNaira(numAmount);
  }
  
  /// Parse a currency string to number
  static double parseNaira(String currencyString) {
    final cleaned = currencyString.replaceAll(RegExp(r'[₦,\s]'), '');
    return double.tryParse(cleaned) ?? 0;
  }
}
