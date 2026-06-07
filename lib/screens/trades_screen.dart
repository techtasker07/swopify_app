import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons/heroicons.dart';
import '../providers/auth_provider.dart';
import '../services/database_service.dart';

class TradesScreen extends StatefulWidget {
  final int initialTabIndex;

  const TradesScreen({
    super.key,
    this.initialTabIndex = 0,
  });

  @override
  State<TradesScreen> createState() => _TradesScreenState();
}

class _TradesScreenState extends State<TradesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> _pendingTrades = [];
  List<Map<String, dynamic>> _acceptedTrades = [];
  List<Map<String, dynamic>> _completedTrades = [];
  List<Map<String, dynamic>> _allTrades = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTabIndex,
    );
    _loadTrades();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadTrades() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(context, listen: false);

    if (authProvider.user == null) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      final trades = await databaseService.getUserTrades(authProvider.user!.id);
      
      setState(() {
        _allTrades = trades;
        _pendingTrades = trades.where((trade) => trade['status'] == 'pending').toList();
        _acceptedTrades = trades.where((trade) => trade['status'] == 'accepted').toList();
        _completedTrades = trades.where((trade) => trade['status'] == 'completed').toList();
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading trades: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _refreshTrades() async {
    await _loadTrades();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Trades'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Pending'),
                  if (_pendingTrades.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.orange,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _pendingTrades.length.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Accepted'),
                  if (_acceptedTrades.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.secondary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _acceptedTrades.length.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Completed'),
                  if (_completedTrades.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _completedTrades.length.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('All'),
                  if (_allTrades.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.grey,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _allTrades.length.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildTradesList(_pendingTrades, 'pending'),
                _buildTradesList(_acceptedTrades, 'accepted'),
                _buildTradesList(_completedTrades, 'completed'),
                _buildTradesList(_allTrades, 'all'),
              ],
            ),
    );
  }

  Widget _buildTradesList(List<Map<String, dynamic>> trades, String type) {
    if (trades.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refreshTrades,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.6,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  HeroIcon(
                    _getEmptyStateIcon(type),
                    style: HeroIconStyle.outline,
                    size: 64,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _getEmptyStateTitle(type),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      _getEmptyStateMessage(type),
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (type == 'pending' || type == 'accepted' || type == 'all') ...[
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () => context.push('/listings'),
                      icon: const HeroIcon(HeroIcons.squares2x2, style: HeroIconStyle.outline, size: 20),
                      label: const Text('Browse Listings'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refreshTrades,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: trades.length,
        itemBuilder: (context, index) {
          final trade = trades[index];
          return _TradeCard(
            trade: trade,
            onTap: () => context.push('/trade-details/${trade['id']}'),
          );
        },
      ),
    );
  }

  HeroIcons _getEmptyStateIcon(String type) {
    switch (type) {
      case 'pending':
        return HeroIcons.clock;
      case 'accepted':
        return HeroIcons.handThumbUp;
      case 'completed':
        return HeroIcons.checkCircle;
      default:
        return HeroIcons.squares2x2;
    }
  }

  String _getEmptyStateTitle(String type) {
    switch (type) {
      case 'pending':
        return 'No Pending Trades';
      case 'accepted':
        return 'No Accepted Trades';
      case 'completed':
        return 'No Completed Trades';
      default:
        return 'No Trades Yet';
    }
  }

  String _getEmptyStateMessage(String type) {
    switch (type) {
      case 'pending':
        return 'You don\'t have any pending trade requests.\nStart trading by browsing listings!';
      case 'accepted':
        return 'You don\'t have any accepted trades.\nAccepted trades are ready for completion!';
      case 'completed':
        return 'You haven\'t completed any trades yet.\nComplete your first trade to see it here!';
      default:
        return 'You haven\'t made any trades yet.\nStart by creating a listing or browsing available items!';
    }
  }
}

class _TradeCard extends StatelessWidget {
  final Map<String, dynamic> trade;
  final VoidCallback onTap;

  const _TradeCard({
    required this.trade,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final status = trade['status'] ?? 'pending';
    final isProposer = trade['is_proposer'] ?? false;
    final otherUser = isProposer ? trade['receiver'] : trade['proposer'];
    final otherUserName = otherUser?['display_name'] ?? 'Unknown User';
    final otherUserAvatar = otherUser?['avatar_url'];
    
    // Get trade items info
    final proposerItems = trade['proposer_items'] as List? ?? [];
    String itemsDescription = 'Trade Items';
    
    if (proposerItems.isNotEmpty) {
      final firstItem = proposerItems.first;
      if (firstItem is Map<String, dynamic>) {
        if (firstItem['title'] != null) {
          itemsDescription = firstItem['title'];
        } else if (firstItem['type'] == 'trade_coin') {
          itemsDescription = '${firstItem['coin_type']} Trade Coins (${firstItem['amount'] ?? 0} TC)';
        } else if (firstItem['type'] == 'time_banking') {
          itemsDescription = 'Time Banking (${firstItem['hours'] ?? 0}h)';
        }
        
        if (proposerItems.length > 1) {
          itemsDescription += ' +${proposerItems.length - 1} more';
        }
      }
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with status and date
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getStatusColor(status).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _getStatusColor(status).withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _getStatusIcon(status),
                          size: 14,
                          color: _getStatusColor(status),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          status.toUpperCase(),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: _getStatusColor(status),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _formatDate(trade['created_at']),
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 12),
              
              // Trade participants and items
              Row(
                children: [
                  // Other user avatar
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: Colors.grey[300],
                    backgroundImage: otherUserAvatar != null ? NetworkImage(otherUserAvatar) : null,
                    child: otherUserAvatar == null
                        ? Text(
                            otherUserName.substring(0, 1).toUpperCase(),
                            style: const TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        : null,
                  ),
                  
                  const SizedBox(width: 12),
                  
                  // Trade info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isProposer ? 'Trade with $otherUserName' : 'Trade from $otherUserName',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          itemsDescription,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  
                  // Arrow icon
                  Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color: Colors.grey[400],
                  ),
                ],
              ),
              
              // Message preview if available
              if (trade['message'] != null && trade['message'].toString().isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    trade['message'],
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[700],
                      fontStyle: FontStyle.italic,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'completed':
        return Colors.green;
      case 'accepted':
        return AppColors.secondary;
      case 'pending':
        return Colors.orange;
      case 'rejected':
        return Colors.red;
      case 'cancelled':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'completed':
        return Icons.check_circle;
      case 'accepted':
        return Icons.handshake;
      case 'pending':
        return Icons.schedule;
      case 'rejected':
        return Icons.cancel;
      case 'cancelled':
        return Icons.block;
      default:
        return Icons.help_outline;
    }
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Unknown date';

    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inDays > 0) {
        return '${difference.inDays}d ago';
      } else if (difference.inHours > 0) {
        return '${difference.inHours}h ago';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes}m ago';
      } else {
        return 'Just now';
      }
    } catch (e) {
      return 'Unknown date';
    }
  }
}