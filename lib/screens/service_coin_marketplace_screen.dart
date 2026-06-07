import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/auth_provider.dart';
import '../services/database_service.dart';
import '../constants/app_colors.dart';
import '../services/opay_payment_service.dart';
import '../screens/opay_payment_screen.dart';
import '../utils/verification_guard.dart';

class ServiceCoinMarketplaceScreen extends StatefulWidget {
  const ServiceCoinMarketplaceScreen({super.key});

  @override
  State<ServiceCoinMarketplaceScreen> createState() =>
      _ServiceCoinMarketplaceScreenState();
}

class _ServiceCoinMarketplaceScreenState
    extends State<ServiceCoinMarketplaceScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> _pricingData = [];
  Map<String, dynamic> _userBalance = {};
  bool _isLoading = true;
  final NumberFormat _currencyFormatter = NumberFormat('#,###', 'en_US');

  String _formatCurrency(num amount) =>
      '₦${_currencyFormatter.format(amount.round())}';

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
        final pricing = await databaseService.getServiceCoinPricing();
        final balance = await databaseService.getUserServiceCoinBalance(
          authProvider.user!.id,
        );
        setState(() {
          _pricingData = pricing;
          _userBalance = balance;
          _isLoading = false;
        });
      } catch (e) {
        print('Error loading service coin data: $e');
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
          _buildBalanceTracker(),
          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              labelColor: AppColors.secondary,
              unselectedLabelColor: Colors.grey,
              indicatorColor: AppColors.secondary,
              tabs: const [
                Tab(text: 'Buy Service Coin'),
                Tab(text: 'Sell Service Coin'),
              ],
            ),
          ),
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

  Widget _buildBalanceTracker() {
    final bscBalance = _userBalance['bsc_balance'] ?? 0;
    final sscBalance = _userBalance['ssc_balance'] ?? 0;
    final gscBalance = _userBalance['gsc_balance'] ?? 0;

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
          _buildCoinChip('BSC', bscBalance, Colors.brown[300]!),
          _buildCoinChip('SSC', sscBalance, Colors.grey[300]!),
          _buildCoinChip('GSC', gscBalance, Colors.amber[300]!),
        ],
      ),
    );
  }

  Widget _buildCoinChip(String type, int balance, Color color) {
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
          'Choose Your Service Coin',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text(
          'Service Coins are used to pay for service listings',
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
        const SizedBox(height: 16),
        ..._pricingData.map((p) => _buildCoinCard(p, 'buy')),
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
          'Sell Your Service Coin',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text(
          'Convert your Service Coins back to cash',
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
        const SizedBox(height: 16),
        ..._pricingData.map((p) => _buildCoinCard(p, 'sell')),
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
      case 'BSC':
        cardColor = Colors.brown[50]!;
        accentColor = Colors.brown[600]!;
        icon = Icons.handyman;
        break;
      case 'SSC':
        cardColor = Colors.grey[100]!;
        accentColor = Colors.grey[700]!;
        icon = Icons.build_circle;
        break;
      case 'GSC':
        cardColor = Colors.amber[50]!;
        accentColor = Colors.amber[700]!;
        icon = Icons.workspace_premium;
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
                            'Service Fee',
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
              final serviceCoins = (hours * 100).toInt();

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
                              if (hours > 1) setDialogState(() => hours -= 1);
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
                              onChanged: (v) => setDialogState(() => hours = v),
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              if (hours < 10) setDialogState(() => hours += 1);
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
                            _summaryRow(
                              'Price per Hour',
                              _formatCurrency(basePrice),
                            ),
                            const SizedBox(height: 6),
                            _summaryRow('Hours', hours.toStringAsFixed(0)),
                            const SizedBox(height: 6),
                            _summaryRow('Subtotal', _formatCurrency(subtotal)),
                            const SizedBox(height: 6),
                            _summaryRow(
                              'Service Fee',
                              '${action == 'buy' ? '+' : '-'}${_formatCurrency(tradeFee)}',
                              isHighlight: true,
                            ),
                            const Divider(height: 16),
                            _summaryRow(
                              'Total',
                              _formatCurrency(total),
                              isBold: true,
                            ),
                            const SizedBox(height: 6),
                            _summaryRow(
                              'Service Coins',
                              '${_currencyFormatter.format(serviceCoins)} SC',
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
                      _processOrder(coinType, hours, action, pricing);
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

  Widget _summaryRow(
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
    Map<String, dynamic> pricing,
  ) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.user == null) return;

    final canTransact = await VerificationGuard.ensureAccountVerification(
      context,
      action: 'make Service Coin transactions',
    );
    if (!canTransact) return;

    final basePrice = pricing['base_price_per_hour'] as num;
    final tradeFee = pricing['trade_fee'] as num;
    final subtotal = basePrice * hours;
    final total = action == 'buy' ? subtotal + tradeFee : subtotal - tradeFee;
    final serviceCoins = (hours * 100).toInt();

    if (action == 'buy') {
      final result = await Navigator.push<PaymentResult>(
        context,
        MaterialPageRoute(
          builder:
              (context) => OpayPaymentScreen(
                amount: total.toDouble(),
                userId: authProvider.user!.id,
                description: 'Purchase $serviceCoins $coinType Service Coins',
              ),
        ),
      );

      if (result != null && result.success) {
        await _completeBuyOrder(
          authProvider.user!.id,
          coinType,
          hours,
          result.reference,
        );
      } else if (result != null && !result.success) {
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
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );

      final orderId = await databaseService.createServiceCoinBuyOrder(
        userId,
        coinType,
        hours,
      );
      await databaseService.completeServiceCoinBuyOrder(orderId);
      await _loadData();

      if (mounted) Navigator.pop(context);
      if (mounted) {
        showDialog(
          context: context,
          builder:
              (_) => AlertDialog(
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
                  children: [
                    const Text('Service Coins added to your wallet!'),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          _summaryRow('Coin Type', coinType),
                          const SizedBox(height: 8),
                          _summaryRow('Amount', '${(hours * 100).toInt()} SC'),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: [
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondary,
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
      if (mounted) Navigator.pop(context);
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
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );

      final orderId = await databaseService.createServiceCoinSellOrder(
        userId,
        coinType,
        hours,
      );
      await Future.delayed(const Duration(seconds: 2));
      await databaseService.completeServiceCoinSellOrder(orderId);
      await _loadData();

      if (mounted) Navigator.pop(context);
      if (mounted) {
        showDialog(
          context: context,
          builder:
              (_) => AlertDialog(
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
                  children: [
                    const Text('Service Coins sold successfully!'),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          _summaryRow('Coin Type', coinType),
                          const SizedBox(height: 8),
                          _summaryRow(
                            'Amount Sold',
                            '${(hours * 100).toInt()} SC',
                          ),
                          const SizedBox(height: 8),
                          _summaryRow('Payout', _formatCurrency(amount)),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: [
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondary,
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
      if (mounted) Navigator.pop(context);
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

  Widget _buildInfoSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, color: Colors.blue[700], size: 18),
              const SizedBox(width: 8),
              Text(
                'About Service Coins',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.blue[700],
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '• BSC (Bronze) — entry-level service trades\n'
            '• SSC (Silver) — mid-tier service trades\n'
            '• GSC (Gold) — premium service trades\n'
            '• Use Service Coins to pay for any service listing',
            style: TextStyle(fontSize: 12, color: Colors.blue[800]),
          ),
        ],
      ),
    );
  }

  Widget _buildSellInfoSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, color: Colors.orange[700], size: 18),
              const SizedBox(width: 8),
              Text(
                'Selling Service Coins',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.orange[700],
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '• Sell your earned Service Coins for cash\n'
            '• A service fee is deducted from the payout\n'
            '• Payout is processed within 24 hours',
            style: TextStyle(fontSize: 12, color: Colors.orange[800]),
          ),
        ],
      ),
    );
  }
}
