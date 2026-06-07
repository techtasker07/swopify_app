import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/auth_provider.dart';
import '../services/database_service.dart';
import '../constants/app_colors.dart';
import '../services/opay_payment_service.dart';
import '../screens/opay_payment_screen.dart';
import '../utils/verification_guard.dart';

class TradeCoinMarketplaceScreen extends StatefulWidget {
  const TradeCoinMarketplaceScreen({super.key});

  @override
  State<TradeCoinMarketplaceScreen> createState() =>
      _TradeCoinMarketplaceScreenState();
}

class _TradeCoinMarketplaceScreenState extends State<TradeCoinMarketplaceScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> _pricingData = [];
  Map<String, dynamic> _userBalance = {};
  bool _isLoading = true;
  final NumberFormat _currencyFormatter = NumberFormat('#,###', 'en_US');

  String _formatCurrency(num amount) {
    return '₦${_currencyFormatter.format(amount.round())}';
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    if (authProvider.user != null) {
      try {
        final pricing = await databaseService.getTradeCoinPricing();
        final balance = await databaseService.getUserTradeCoinBalance(
          authProvider.user!.id,
        );

        setState(() {
          _pricingData = pricing;
          _userBalance = balance;
          _isLoading = false;
        });
      } catch (e) {
        print('Error loading data: $e');
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      body: Column(
        children: [
          // Compact balance tracker
          _buildCompactBalanceTracker(),

          // Tabs
          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              labelColor: AppColors.secondary,
              unselectedLabelColor: Colors.grey,
              indicatorColor: AppColors.secondary,
              tabs: const [
                Tab(text: 'Buy Trade Coin'),
                Tab(text: 'Sell Trade Coin'),
              ],
            ),
          ),

          // Tab views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [_buildBuyTab(), _buildSellTab()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactBalanceTracker() {
    final stcBalance = _userBalance['stc_balance'] ?? 0;
    final dtcBalance = _userBalance['dtc_balance'] ?? 0;
    final gtcBalance = _userBalance['gtc_balance'] ?? 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.secondary,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildCompactCoinChip('STC', stcBalance, Colors.grey[300]!),
          _buildCompactCoinChip(
            'DTC',
            dtcBalance,
            AppColors.secondary.withOpacity(0.3),
          ),
          _buildCompactCoinChip('GTC', gtcBalance, Colors.amber[300]!),
        ],
      ),
    );
  }

  Widget _buildCompactCoinChip(String type, int balance, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            '$type: ${_currencyFormatter.format(balance)}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBuyTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Choose Your Trade Coin',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text(
          'Select the type and amount of Trade Coin you want to purchase',
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
        const SizedBox(height: 16),

        ..._pricingData.map((pricing) => _buildCoinCard(pricing, 'buy')),

        const SizedBox(height: 24),
        _buildInfoSection(),
      ],
    );
  }

  Widget _buildSellTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Sell Your Trade Coin',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text(
          'Convert your Trade Coin back to cash',
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
        const SizedBox(height: 16),

        ..._pricingData.map((pricing) => _buildCoinCard(pricing, 'sell')),

        const SizedBox(height: 24),
        _buildSellInfoSection(),
      ],
    );
  }

  Widget _buildCoinCard(Map<String, dynamic> pricing, String action) {
    final coinType = pricing['coin_type'] as String;
    final coinName = pricing['coin_name'] as String;
    final basePrice = pricing['base_price_per_hour'] as num;
    final tradeFee = pricing['trade_fee'] as num;
    final description = pricing['description'] as String? ?? '';

    Color cardColor;
    Color accentColor;
    IconData icon;

    switch (coinType) {
      case 'STC':
        cardColor = Colors.grey[100]!;
        accentColor = Colors.grey[700]!;
        icon = Icons.stars;
        break;
      case 'DTC':
        cardColor = AppColors.secondary.withOpacity(0.1);
        accentColor = AppColors.secondary;
        icon = Icons.diamond;
        break;
      case 'GTC':
        cardColor = Colors.amber[50]!;
        accentColor = Colors.amber[700]!;
        icon = Icons.emoji_events;
        break;
      default:
        cardColor = Colors.grey[100]!;
        accentColor = Colors.grey[700]!;
        icon = Icons.monetization_on;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accentColor.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: accentColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, color: accentColor, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            coinName,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: accentColor,
                            ),
                          ),
                          Text(
                            description,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('1 Hour', style: TextStyle(fontSize: 12)),
                          Text(
                            _formatCurrency(basePrice),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: accentColor,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Trade Fee',
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                          Text(
                            _formatCurrency(tradeFee),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: accentColor,
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(12),
                bottomRight: Radius.circular(12),
              ),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _showOrderDialog(pricing, action),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(12),
                  bottomRight: Radius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        action == 'buy' ? Icons.shopping_cart : Icons.sell,
                        color: Colors.white,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        action == 'buy' ? 'Buy Now' : 'Sell Now',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showOrderDialog(Map<String, dynamic> pricing, String action) {
    final coinType = pricing['coin_type'] as String;
    final coinName = pricing['coin_name'] as String;
    final basePrice = pricing['base_price_per_hour'] as num;
    final tradeFee = pricing['trade_fee'] as num;

    double hours = 1.0;

    showDialog(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder: (context, setDialogState) {
              final subtotal = basePrice * hours;
              final total =
                  action == 'buy' ? subtotal + tradeFee : subtotal - tradeFee;
              final tradeCoins = (hours * 100).toInt();

              return AlertDialog(
                title: Text(
                  '${action == 'buy' ? 'Buy' : 'Sell'} $coinName',
                  style: const TextStyle(fontSize: 16),
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Select Hours',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          IconButton(
                            onPressed: () {
                              if (hours > 1) {
                                setDialogState(() => hours -= 1);
                              }
                            },
                            icon: const Icon(
                              Icons.remove_circle_outline,
                              size: 20,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                          Expanded(
                            child: Slider(
                              value: hours,
                              min: 1,
                              max: 10,
                              divisions: 9,
                              label: hours.toStringAsFixed(0),
                              onChanged: (value) {
                                setDialogState(() => hours = value);
                              },
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              if (hours < 10) {
                                setDialogState(() => hours += 1);
                              }
                            },
                            icon: const Icon(
                              Icons.add_circle_outline,
                              size: 20,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                      Center(
                        child: Text(
                          '${hours.toStringAsFixed(0)} Hours',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          children: [
                            _buildSummaryRow(
                              'Price per Hour',
                              _formatCurrency(basePrice),
                            ),
                            const SizedBox(height: 6),
                            _buildSummaryRow('Hours', hours.toStringAsFixed(0)),
                            const SizedBox(height: 6),
                            _buildSummaryRow(
                              'Subtotal',
                              _formatCurrency(subtotal),
                            ),
                            const SizedBox(height: 6),
                            _buildSummaryRow(
                              'Trade Fee',
                              '${action == 'buy' ? '+' : '-'}${_formatCurrency(tradeFee)}',
                              isHighlight: true,
                            ),
                            const Divider(height: 16),
                            _buildSummaryRow(
                              'Total',
                              _formatCurrency(total),
                              isBold: true,
                            ),
                            const SizedBox(height: 6),
                            _buildSummaryRow(
                              'Trade Coins',
                              '${_currencyFormatter.format(tradeCoins)} TC',
                              isBold: true,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel', style: TextStyle(fontSize: 13)),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      _processOrder(coinType, hours, action);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                    ),
                    child: Text(
                      action == 'buy' ? 'Confirm Purchase' : 'Confirm Sale',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              );
            },
          ),
    );
  }

  Widget _buildSummaryRow(
    String label,
    String value, {
    bool isBold = false,
    bool isHighlight = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isBold ? 13 : 12,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            color: isHighlight ? Colors.orange : Colors.black87,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 13 : 12,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            color: isHighlight ? Colors.orange : Colors.black87,
          ),
        ),
      ],
    );
  }

  Future<void> _processOrder(
    String coinType,
    double hours,
    String action,
  ) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    if (authProvider.user == null) return;

    final canTransact = await VerificationGuard.ensureAccountVerification(
      context,
      action: 'make Trade Coin transactions',
    );
    if (!canTransact) return;

    // Get pricing for calculation
    final pricing = _pricingData.firstWhere((p) => p['coin_type'] == coinType);
    final basePrice = pricing['base_price_per_hour'] as num;
    final tradeFee = pricing['trade_fee'] as num;
    final subtotal = basePrice * hours;
    final total = action == 'buy' ? subtotal + tradeFee : subtotal - tradeFee;
    final tradeCoins = (hours * 100).toInt();

    if (action == 'buy') {
      // Navigate to Opay payment screen for buying
      final result = await Navigator.push<PaymentResult>(
        context,
        MaterialPageRoute(
          builder:
              (context) => OpayPaymentScreen(
                amount: total.toDouble(),
                userId: authProvider.user!.id,
                description: 'Purchase $tradeCoins $coinType Trade Coins',
              ),
        ),
      );

      if (result != null && result.success) {
        // Payment successful, complete the order
        await _completeBuyOrder(
          authProvider.user!.id,
          coinType,
          hours,
          result.reference,
        );
      } else if (result != null && !result.success) {
        // Payment failed
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result.message),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } else {
      // For selling, process directly (payout to user's account)
      await _processSellOrder(
        authProvider.user!.id,
        coinType,
        hours,
        total.toDouble(),
      );
    }
  }

  Future<void> _completeBuyOrder(
    String userId,
    String coinType,
    double hours,
    String paymentReference,
  ) async {
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    try {
      // Show loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      // Create and complete buy order
      final orderId = await databaseService.createTradeCoinBuyOrder(
        userId,
        coinType,
        hours,
      );

      await databaseService.completeTradeCoinBuyOrder(orderId);

      // Reload data
      await _loadData();

      // Close loading
      if (mounted) Navigator.pop(context);

      // Show success
      if (mounted) {
        showDialog(
          context: context,
          builder:
              (context) => AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                title: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.green[100],
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_circle,
                        color: Colors.green,
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text('Success!', style: TextStyle(fontSize: 20)),
                  ],
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Your Trade Coins have been added to your wallet!',
                      style: TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          _buildSuccessRow('Coin Type', coinType),
                          const SizedBox(height: 8),
                          _buildSuccessRow(
                            'Amount',
                            '${(hours * 100).toInt()} TC',
                          ),
                          const SizedBox(height: 8),
                          _buildSuccessRow(
                            'Reference',
                            '${paymentReference.substring(0, 20)}...',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: [
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00C853),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Done',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
        );
      }
    } catch (e) {
      // Close loading
      if (mounted) Navigator.pop(context);

      // Show error
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _processSellOrder(
    String userId,
    String coinType,
    double hours,
    double amount,
  ) async {
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    try {
      // Show loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      // Create and complete sell order
      final orderId = await databaseService.createTradeCoinSellOrder(
        userId,
        coinType,
        hours,
      );

      // Simulate payout processing
      await Future.delayed(const Duration(seconds: 2));

      await databaseService.completeTradeCoinSellOrder(orderId);

      // Reload data
      await _loadData();

      // Close loading
      if (mounted) Navigator.pop(context);

      // Show success with payout info
      if (mounted) {
        showDialog(
          context: context,
          builder:
              (context) => AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                title: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.green[100],
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_circle,
                        color: Colors.green,
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'Sale Complete!',
                      style: TextStyle(fontSize: 20),
                    ),
                  ],
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Your Trade Coins have been sold successfully!',
                      style: TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          _buildSuccessRow('Coin Type', coinType),
                          const SizedBox(height: 8),
                          _buildSuccessRow(
                            'Amount Sold',
                            '${(hours * 100).toInt()} TC',
                          ),
                          const SizedBox(height: 8),
                          _buildSuccessRow('Payout', _formatCurrency(amount)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.secondary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.secondary.withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: AppColors.secondary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Funds will be transferred to your Opay account within 24-48 hours',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.secondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: [
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00C853),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Done',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
        );
      }
    } catch (e) {
      // Close loading
      if (mounted) Navigator.pop(context);

      // Show error
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildSuccessRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: Colors.grey)),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.secondary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.secondary.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, color: AppColors.secondary, size: 18),
              const SizedBox(width: 6),
              Text(
                'How It Works',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '• 1 Hour = 100 Trade Coins\n'
            '• Choose your preferred coin type (Silver, Diamond, or Gold)\n'
            '• Select the number of hours you want to purchase\n'
            '• A small trade fee applies to each transaction\n'
            '• Trade Coins are instantly added to your wallet',
            style: TextStyle(fontSize: 11, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildSellInfoSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.orange[50],
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.orange[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, color: Colors.orange[700], size: 18),
              const SizedBox(width: 6),
              Text(
                'Selling Information',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange[700],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '• Convert your Trade Coins back to cash\n'
            '• A trade fee is deducted from your total\n'
            '• Funds are processed within 24-48 hours\n'
            '• Minimum sale: 1 hour (100 Trade Coins)\n'
            '• You must have sufficient balance to sell',
            style: TextStyle(fontSize: 11, height: 1.5),
          ),
        ],
      ),
    );
  }
}
