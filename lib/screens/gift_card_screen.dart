import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../providers/auth_provider.dart';
import '../services/database_service.dart';

class GiftCardScreen extends StatefulWidget {
  const GiftCardScreen({super.key});

  @override
  State<GiftCardScreen> createState() => _GiftCardScreenState();
}

class _GiftCardScreenState extends State<GiftCardScreen> {
  int _giftCardBalance = 0;
  int _stcBalance = 0;
  int _dtcBalance = 0;
  int _gtcBalance = 0;
  int _totalEarned = 0;
  int _totalSpent = 0;
  int _totalReceived = 0;
  int _totalSent = 0;
  List<Map<String, dynamic>> _transactions = [];
  bool _isLoading = true;

  // Trade Coin pricing - loaded from database
  final Map<String, double> _coinPrices = {
    'STC': 1450.0,
    'DTC': 3450.0,
    'GTC': 5450.0,
  };

  // Weighted average price for display
  double _averagePrice = 1450.0;

  // Number formatter for Naira amounts
  final NumberFormat _currencyFormatter = NumberFormat('#,###', 'en_US');

  String _formatNaira(double amount) {
    return '₦${_currencyFormatter.format(amount.round())}';
  }

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  Future<void> _loadTransactions() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    if (authProvider.user != null) {
      try {
        final transactions = await databaseService.getGiftCardTransactions(
          authProvider.user!.id,
        );

        // Calculate balances and stats from transactions
        int balance = 0;
        int stcBalance = 0;
        int dtcBalance = 0;
        int gtcBalance = 0;
        int totalEarned = 0;
        int totalSpent = 0;
        int totalReceived = 0;
        int totalSent = 0;

        for (var transaction in transactions) {
          final amount = transaction['amount'] as int? ?? 0;
          final transactionType = transaction['transaction_type'] as String?;
          final coinType = transaction['coin_type'] as String? ?? 'STC';
          final fromUserId = transaction['from_user_id'] as String?;
          final toUserId = transaction['to_user_id'] as String?;

          if (transactionType == 'earned') {
            balance += amount;
            totalEarned += amount;
            // Update coin balance by type
            switch (coinType) {
              case 'STC':
                stcBalance += amount;
                break;
              case 'DTC':
                dtcBalance += amount;
                break;
              case 'GTC':
                gtcBalance += amount;
                break;
            }
          } else if (transactionType == 'received') {
            balance += amount;
            totalReceived += amount;
            // Update coin balance by type
            switch (coinType) {
              case 'STC':
                stcBalance += amount;
                break;
              case 'DTC':
                dtcBalance += amount;
                break;
              case 'GTC':
                gtcBalance += amount;
                break;
            }
          } else if (transactionType == 'sent') {
            balance -= amount;
            totalSent += amount;
          }

          // Legacy support: calculate from user IDs if transaction_type is not set
          if (transactionType == null) {
            if (toUserId == authProvider.user!.id) {
              balance += amount;
              totalReceived += amount;
            } else if (fromUserId == authProvider.user!.id) {
              balance -= amount;
              totalSent += amount;
            }
          }
        }

        totalSpent = totalSent; // For display purposes

        // Calculate weighted average price
        double weightedAverage = _calculateWeightedAverage(
          stcBalance,
          dtcBalance,
          gtcBalance,
        );

        setState(() {
          _transactions = List<Map<String, dynamic>>.from(transactions);
          _giftCardBalance = balance;
          _stcBalance = stcBalance;
          _dtcBalance = dtcBalance;
          _gtcBalance = gtcBalance;
          _totalEarned = totalEarned;
          _totalSpent = totalSpent;
          _totalReceived = totalReceived;
          _totalSent = totalSent;
          _averagePrice = weightedAverage;
          _isLoading = false;
        });
      } catch (e) {
        print('Error loading transactions: $e');
        setState(() => _isLoading = false);
      }
    }
  }

  double _calculateWeightedAverage(int stc, int dtc, int gtc) {
    final totalCoins = stc + dtc + gtc;
    if (totalCoins == 0) return _coinPrices['STC']!;

    final stcValue = stc * _coinPrices['STC']!;
    final dtcValue = dtc * _coinPrices['DTC']!;
    final gtcValue = gtc * _coinPrices['GTC']!;

    return (stcValue + dtcValue + gtcValue) / totalCoins;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Hero Section
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.secondary, Color.fromARGB(255, 18, 81, 184)],
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: AppColors.secondary.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Trade Coin Icon
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.card_giftcard,
                    color: Colors.white,
                    size: 20,
                  ),
                ),

                const SizedBox(height: 6),

                // Headline
                const Text(
                  'Trade Coin',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),

                const SizedBox(height: 4),

                // Subheadline
                const Text(
                  'Buy, sell, and trade Trade Coin seamlessly\nEarn rewards with every transaction',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    height: 1.4,
                  ),
                ),

                const SizedBox(height: 10),

                // Balance Display
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Your Balance',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 10,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            _giftCardBalance.toString(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -1,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Trade Coin',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.9),
                              fontSize: 9,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '≈ ${_formatNaira(_giftCardBalance * _averagePrice)}',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Hero CTA Button - Now Active!
          SizedBox(
            width: double.infinity,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.green.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ElevatedButton(
                onPressed: () => context.push('/trade-coin-marketplace'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.storefront_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Browse Trade Coin Marketplace',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 24),

          // Quick Stats Section
          const Text(
            'Activity Overview',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),

          const SizedBox(height: 12),

          // Stats Cards
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  icon: Icons.trending_up,
                  iconColor: AppColors.secondary,
                  bgColor: AppColors.secondary.withOpacity(0.1),
                  label: 'Earned',
                  value: _totalEarned.toString(),
                  isPositive: true,
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: _StatCard(
                  icon: Icons.arrow_downward_rounded,
                  iconColor: AppColors.secondary,
                  bgColor: AppColors.secondary.withOpacity(0.1),
                  label: 'Received',
                  value: _totalReceived.toString(),
                  isPositive: true,
                ),
              ),
              const SizedBox(width: 10),

              Expanded(
                child: _StatCard(
                  icon: Icons.arrow_upward_rounded,
                  iconColor: AppColors.secondary,
                  bgColor: AppColors.secondary.withOpacity(0.1),
                  label: 'Sent',
                  value: _totalSent.toString(),
                  isPositive: false,
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Transaction History
          const Text(
            'Transaction History',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),

          const SizedBox(height: 12),

          if (_transactions.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(40),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey[200]!),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 48,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No transactions yet',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Your Trade Coin activity will appear here',
                    style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.08),
                    spreadRadius: 0,
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ..._transactions.map(
                    (transaction) => _TransactionItem(transaction: transaction),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 32),

          // How It Works Section
          const Text(
            'How Trade Coin Work',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.08),
                  spreadRadius: 0,
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Column(
              children: [
                _HowItWorksStep(
                  stepNumber: '1',
                  icon: Icons.shopping_bag_outlined,
                  title: 'Earn Trade Coin',
                  description:
                      'Complete trades, get great reviews, and refer friends to earn rewards',
                ),
                SizedBox(height: 20),
                _HowItWorksStep(
                  stepNumber: '2',
                  icon: Icons.storefront_outlined,
                  title: 'Browse Marketplace',
                  description:
                      'Discover and purchase Trade Coin from top brands (coming soon)',
                ),
                SizedBox(height: 20),
                _HowItWorksStep(
                  stepNumber: '3',
                  icon: Icons.swap_horiz_rounded,
                  title: 'Trade & Redeem',
                  description:
                      'Send Trade Coin to friends or redeem them for real value',
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),

          // Exchange Rate
          const Text(
            'Current Exchange Rates',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),

          const SizedBox(height: 16),

          // STC Rate
          Container(
            padding: const EdgeInsets.all(20),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.secondary.withOpacity(0.1), Colors.indigo[50]!],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.secondary.withOpacity(0.2)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.secondary.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.star,
                            color: AppColors.secondary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Standard Trade Coin (STC)',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            Text(
                              'Basic rewards',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Text(
                      _formatNaira(_coinPrices['STC']!),
                      style: TextStyle(
                        color: AppColors.secondary,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                if (_stcBalance > 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Your STC Balance:',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[700],
                          ),
                        ),
                        Text(
                          '$_stcBalance STC ≈ ${_formatNaira(_stcBalance * _coinPrices['STC']!)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // DTC Rate
          Container(
            padding: const EdgeInsets.all(20),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.purple[50]!, Colors.deepPurple[50]!],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.purple[100]!),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.purple[100],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.diamond,
                            color: Colors.purple[700],
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Diamond Trade Coin (DTC)',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            Text(
                              'Premium rewards',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Text(
                      _formatNaira(_coinPrices['DTC']!),
                      style: TextStyle(
                        color: Colors.purple[700],
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                if (_dtcBalance > 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Your DTC Balance:',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[700],
                          ),
                        ),
                        Text(
                          '$_dtcBalance DTC ≈ ${_formatNaira(_dtcBalance * _coinPrices['DTC']!)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // GTC Rate
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.amber[50]!, Colors.orange[50]!],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.amber[100]!),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.amber[100],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.emoji_events,
                            color: Colors.amber[700],
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Gold Trade Coin (GTC)',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            Text(
                              'Elite rewards',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Text(
                      _formatNaira(_coinPrices['GTC']!),
                      style: TextStyle(
                        color: Colors.amber[700],
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                if (_gtcBalance > 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Your GTC Balance:',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[700],
                          ),
                        ),
                        Text(
                          '$_gtcBalance GTC ≈ ${_formatNaira(_gtcBalance * _coinPrices['GTC']!)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 32),

          // Ways to Earn
          const Text(
            'Earn More Trade Coin',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.08),
                  spreadRadius: 0,
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Column(
              children: [
                _EarningMethod(
                  icon: Icons.handshake_outlined,
                  iconColor: AppColors.secondary,
                  title: 'Complete Trades',
                  amount: '+10-50',
                  description: 'Earn Trade Coin for every successful trade',
                ),
                SizedBox(height: 16),
                _EarningMethod(
                  icon: Icons.star_outline,
                  iconColor: AppColors.secondary,
                  title: 'Get 5-Star Reviews',
                  amount: '+25',
                  description: 'Bonus rewards for excellent service',
                ),
                SizedBox(height: 16),
                _EarningMethod(
                  icon: Icons.people_outline,
                  iconColor: AppColors.secondary,
                  title: 'Refer Friends',
                  amount: '+100',
                  description: 'When they complete their first trade',
                ),
              ],
            ),
          ),

          const SizedBox(height: 80), // Space for FAB
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color bgColor;
  final String label;
  final String value;
  final bool isPositive;

  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.bgColor,
    required this.label,
    required this.value,
    required this.isPositive,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 3,
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),

          const SizedBox(height: 6),

          Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),

          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: isPositive ? Colors.green : Colors.black,
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionItem extends StatelessWidget {
  final Map<String, dynamic> transaction;

  const _TransactionItem({required this.transaction});

  @override
  Widget build(BuildContext context) {
    final transactionType =
        transaction['transaction_type'] as String? ?? 'unknown';
    final isReceived =
        transactionType == 'received' || transactionType == 'earned';
    final amount = transaction['amount'] ?? 0;

    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: Colors.grey[200],
            child: Icon(
              _getTransactionIcon(transaction['transaction_type']),
              color: Colors.black,
              size: 20,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _getTransactionTitle(transaction),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Colors.black,
                  ),
                ),

                Text(
                  _formatDate(transaction['created_at']),
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isReceived ? '+' : '-'}$amount',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isReceived ? Colors.green : Colors.red,
                ),
              ),

              Text(
                isReceived ? 'received' : 'sent',
                style: const TextStyle(fontSize: 10, color: Colors.grey),
              ),
            ],
          ),
        ],
      ),
    );
  }

  IconData _getTransactionIcon(String? type) {
    switch (type) {
      case 'earned':
        return Icons.star;
      case 'received':
        return Icons.arrow_downward;
      case 'sent':
        return Icons.arrow_upward;
      default:
        return Icons.swap_horiz;
    }
  }

  String _formatDate(dynamic date) {
    if (date == null) return 'Unknown date';
    try {
      final DateTime dateTime = date is String ? DateTime.parse(date) : date;
      final now = DateTime.now();
      final difference = now.difference(dateTime);

      if (difference.inDays == 0) {
        return 'Today ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
      } else if (difference.inDays == 1) {
        return 'Yesterday';
      } else if (difference.inDays < 7) {
        return '${difference.inDays} days ago';
      } else {
        return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
      }
    } catch (e) {
      return 'Unknown date';
    }
  }

  String _getTransactionTitle(Map<String, dynamic> transaction) {
    final type = transaction['transaction_type'] as String? ?? 'unknown';
    final note = transaction['note'] as String?;

    switch (type) {
      case 'received':
        return note ?? 'Trade Coin Received';
      case 'sent':
        return note ?? 'Trade Coin Sent';
      case 'earned':
        return note ?? 'Trade Coin Earned';
      default:
        return 'Transaction';
    }
  }
}

class _ExchangeRateRow extends StatelessWidget {
  final String amount;
  final String value;

  const _ExchangeRateRow({required this.amount, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            amount,
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),

          Text(
            value,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.black,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _HowItWorksStep extends StatelessWidget {
  final String stepNumber;
  final IconData icon;
  final String title;
  final String description;

  const _HowItWorksStep({
    required this.stepNumber,
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Step Number Badge
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.secondary, Color.fromARGB(255, 24, 81, 173)],
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(
              stepNumber,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Content
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: AppColors.secondary),
                  const SizedBox(width: 6),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey[600],
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EarningMethod extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String amount;
  final String description;

  const _EarningMethod({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.amount,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Icon
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        const SizedBox(width: 12),
        // Content
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.green[200]!),
                    ),
                    child: Text(
                      amount,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.green[700],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey[600],
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
