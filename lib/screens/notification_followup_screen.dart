import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons/heroicons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/database_service.dart';

class NotificationFollowupScreen extends StatefulWidget {
  final String notificationId;
  final String action;

  const NotificationFollowupScreen({
    super.key,
    required this.notificationId,
    required this.action,
  });

  @override
  State<NotificationFollowupScreen> createState() =>
      _NotificationFollowupScreenState();
}

class _NotificationFollowupScreenState
    extends State<NotificationFollowupScreen> {
  Map<String, dynamic>? _notification;
  Map<String, dynamic>? _trade;
  bool _isLoading = true;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _loadNotificationAndTrade();
  }

  Future<void> _loadNotificationAndTrade() async {
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    try {
      final notification = await databaseService.getNotification(
        widget.notificationId,
      );

      if (notification != null) {
        setState(() {
          _notification = notification;
        });

        // If this is a trade-related notification, load the trade details
        final metadata =
            notification['metadata'] as Map<String, dynamic>? ?? {};
        final tradeId = metadata['trade_id'] as String?;

        if (tradeId != null) {
          final trade = await databaseService.getTradeDetails(tradeId);
          setState(() {
            _trade = trade;
          });
        }
      }
    } catch (e) {
      print('Error loading notification and trade details: $e');
    }

    setState(() => _isLoading = false);
  }

  Future<void> _updateTradeStatus(String status) async {
    if (_isUpdating || _trade == null) return;

    setState(() => _isUpdating = true);

    try {
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );
      await databaseService.updateTradeStatus(_trade!['id'], status);

      // Reload the trade data to get updated status
      await _reloadTradeData();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Trade ${status.toLowerCase()} successfully!')),
      );

      // Navigate back to notifications after successful action
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) {
          context.go('/notifications');
        }
      });
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to update trade: $e')));
    } finally {
      setState(() => _isUpdating = false);
    }
  }

  Future<void> _reloadTradeData() async {
    if (_trade == null) return;

    try {
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );
      final updatedTrade = await databaseService.getTradeDetails(_trade!['id']);

      if (updatedTrade != null) {
        setState(() {
          _trade = updatedTrade;
        });
      }
    } catch (e) {
      print('Error reloading trade data: $e');
    }
  }

  Future<void> _showCompletionCodeDialog(bool isProposer) async {
    final TextEditingController codeController = TextEditingController();
    final hasExistingCode = _trade?['completion_code'] != null;

    final result = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(
              isProposer ? 'Set Completion Code' : 'Enter Completion Code',
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isProposer
                      ? 'Create a completion code that both parties will use to confirm the trade completion.'
                      : 'Enter the completion code provided by the proposer to complete this trade.',
                  style: TextStyle(color: Colors.grey[600]),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: codeController,
                  decoration: InputDecoration(
                    labelText: 'Completion Code',
                    hintText:
                        isProposer
                            ? 'e.g., TRADE123'
                            : 'Enter code from proposer',
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.lock),
                  ),
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 10,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  final code = codeController.text.trim().toUpperCase();
                  if (code.isNotEmpty) {
                    Navigator.of(context).pop(code);
                  }
                },
                child: Text(isProposer ? 'Set Code' : 'Complete Trade'),
              ),
            ],
          ),
    );

    if (result != null) {
      await _handleCompletionCode(result, isProposer);
    }
  }

  Future<void> _handleCompletionCode(String code, bool isProposer) async {
    if (_isUpdating || _trade == null) return;

    setState(() => _isUpdating = true);

    try {
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );

      if (isProposer) {
        await databaseService.setCompletionCode(_trade!['id'], code);
        // Reload trade data to get updated completion code
        await _reloadTradeData();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Completion code set successfully!')),
        );
      } else {
        final success = await databaseService.verifyCompletionCode(
          _trade!['id'],
          code,
        );
        if (success) {
          // Reload trade data to get updated status
          await _reloadTradeData();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Trade completed successfully!')),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Invalid completion code. Please check with the proposer.',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_notification == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Notification'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.go('/notifications'),
          ),
        ),
        body: const Center(
          child: Text(
            'Notification not found',
            style: TextStyle(fontSize: 18, color: Colors.grey),
          ),
        ),
      );
    }

    // If this is a trade notification but no trade data, show error
    final metadata = _notification!['metadata'] as Map<String, dynamic>? ?? {};
    final isTradeNotification = metadata['trade_id'] != null;

    if (isTradeNotification && _trade == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Trade Details'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.go('/notifications'),
          ),
        ),
        body: const Center(
          child: Text(
            'Trade not found',
            style: TextStyle(fontSize: 18, color: Colors.grey),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_getScreenTitle()),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/notifications'),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Notification Header
            _buildNotificationHeader(),

            const SizedBox(height: 20),

            // Trade Details (if applicable)
            if (isTradeNotification && _trade != null) ...[
              _buildTradeDetails(),
              const SizedBox(height: 20),
            ],

            // Action Buttons
            _buildActionButtons(),
          ],
        ),
      ),
    );
  }

  String _getScreenTitle() {
    switch (widget.action) {
      case 'accept':
        return 'Accept Trade';
      case 'reject':
        return 'Reject Trade';
      case 'complete':
        return 'Complete Trade';
      default:
        return 'Trade Action';
    }
  }

  Widget _buildNotificationHeader() {
    final notification = _notification!;
    final metadata = notification['metadata'] as Map<String, dynamic>? ?? {};

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.secondary.withOpacity(0.1), Colors.purple[50]!],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.secondary.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _getNotificationIcon(notification['type']),
                color: AppColors.secondary,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  notification['title'] ?? 'Trade Notification',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.secondaryDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            notification['message'] ?? 'No message available',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[700],
              height: 1.4,
            ),
          ),
          if (metadata['sender_name'] != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.person, size: 16, color: Colors.grey[600]),
                const SizedBox(width: 6),
                Text(
                  'From: ${metadata['sender_name']}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTradeDetails() {
    if (_trade == null) return const SizedBox.shrink();

    final trade = _trade!;
    final currentUser = Supabase.instance.client.auth.currentUser;
    final isProposer = currentUser?.id == trade['proposer_id'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Trade Details',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),

        // Trade Status
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _getStatusColor(trade['status']).withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _getStatusColor(trade['status']).withOpacity(0.3),
            ),
          ),
          child: Row(
            children: [
              Icon(
                _getStatusIcon(trade['status']),
                color: _getStatusColor(trade['status']),
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Status: ${trade['status'].toString().toUpperCase()}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: _getStatusColor(trade['status']),
                      ),
                    ),
                    Text(
                      'Trade ID: ${trade['id']}',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Participants - Music Duo Style (same as trade details screen)
        _buildMusicDuoParticipants(trade, isProposer),

        const SizedBox(height: 16),

        // Proposed Items
        if (trade['proposer_items'] != null) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[200]!),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Proposed Items',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                _buildItemsList(trade['proposer_items']),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Trade Information
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[200]!),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Trade Information',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const HeroIcon(
                    HeroIcons.mapPin,
                    style: HeroIconStyle.outline,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Location:',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      trade['meeting_location'] ?? 'Not specified',
                      style: TextStyle(color: Colors.grey[700]),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const HeroIcon(
                    HeroIcons.calendar,
                    style: HeroIconStyle.outline,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Created:',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatDate(trade['created_at']),
                    style: TextStyle(color: Colors.grey[700]),
                  ),
                ],
              ),

              // Show completion date if trade is completed
              if (trade['completed_at'] != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const HeroIcon(
                      HeroIcons.checkCircle,
                      style: HeroIconStyle.outline,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Completed:',
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatDate(trade['completed_at']),
                      style: TextStyle(color: Colors.green[700]),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),

        // Message section if available
        if (trade['message'] != null &&
            trade['message'].toString().isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.secondary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.secondary.withOpacity(0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Message',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  trade['message'],
                  style: const TextStyle(fontSize: 14, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMusicDuoParticipants(
    Map<String, dynamic> trade,
    bool isProposer,
  ) {
    final proposerName = trade['proposer_name'] ?? 'Unknown User';
    final receiverName = trade['receiver_name'] ?? 'Unknown User';
    final proposerAvatar = trade['proposer_avatar'];
    final receiverAvatar = trade['receiver_avatar'];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.secondary.withOpacity(0.1), Colors.purple[50]!],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.secondary.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          // Title
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.music_note, color: AppColors.secondary, size: 20),
              const SizedBox(width: 8),
              Text(
                'Trade Participants',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.secondaryDark,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.music_note, color: Colors.purple[600], size: 20),
            ],
          ),

          const SizedBox(height: 20),

          // Participants
          Row(
            children: [
              // Proposer
              Expanded(
                child: _buildMusicDuoParticipant(
                  name: proposerName,
                  avatarUrl: proposerAvatar,
                  isCurrentUser: isProposer,
                  role: 'Proposer',
                  color: AppColors.secondary,
                ),
              ),

              // "FT" connector
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: [
                    Container(
                      height: 2,
                      width: 30,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.secondary.withOpacity(0.5),
                            Colors.purple[300]!,
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.secondary.withOpacity(0.7),
                            Colors.purple[400]!,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'FT',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      height: 2,
                      width: 30,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.secondary.withOpacity(0.5),
                            Colors.purple[300]!,
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Receiver
              Expanded(
                child: _buildMusicDuoParticipant(
                  name: receiverName,
                  avatarUrl: receiverAvatar,
                  isCurrentUser: !isProposer,
                  role: 'Receiver',
                  color: Colors.purple,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMusicDuoParticipant({
    required String name,
    String? avatarUrl,
    required bool isCurrentUser,
    required String role,
    required Color color,
  }) {
    return Column(
      children: [
        // Avatar
        Stack(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: color.withOpacity(0.5), width: 2),
                gradient:
                    avatarUrl == null
                        ? LinearGradient(colors: [color.withOpacity(0.3), color.withOpacity(0.7)])
                        : null,
              ),
              child: ClipOval(
                child:
                    avatarUrl != null
                        ? Image.network(
                          avatarUrl,
                          width: 60,
                          height: 60,
                          fit: BoxFit.cover,
                          errorBuilder:
                              (context, error, stackTrace) => Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [color.withOpacity(0.3), color.withOpacity(0.7)],
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    name.substring(0, 1).toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                        )
                        : Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [color.withOpacity(0.3), color.withOpacity(0.7)],
                            ),
                          ),
                          child: Center(
                            child: Text(
                              name.substring(0, 1).toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
              ),
            ),
            if (isCurrentUser)
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white, width: 1),
                  ),
                  child: const Text(
                    'YOU',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),

        const SizedBox(height: 8),

        Text(
          name,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: color,
          ),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),

        const SizedBox(height: 4),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withOpacity(0.5)),
          ),
          child: Text(
            role,
            style: TextStyle(
              fontSize: 10,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Unknown date';

    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inDays > 0) {
        return '${difference.inDays} day${difference.inDays > 1 ? 's' : ''} ago';
      } else if (difference.inHours > 0) {
        return '${difference.inHours} hour${difference.inHours > 1 ? 's' : ''} ago';
      } else {
        return 'Just now';
      }
    } catch (e) {
      return 'Unknown date';
    }
  }

  Widget _buildItemsList(dynamic items) {
    if (items == null) return const Text('No items specified');

    List<dynamic> itemList = [];
    if (items is List) {
      itemList = items;
    } else if (items is String) {
      return Text(items);
    }

    if (itemList.isEmpty) {
      return const Text('No items specified');
    }

    return Column(
      children:
          itemList.map((item) {
            if (item is Map<String, dynamic>) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Row(
                  children: [
                    Icon(
                      _getItemIcon(item),
                      color: AppColors.secondary,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        item['title'] ?? 'Unknown Item',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }
            return const SizedBox.shrink();
          }).toList(),
    );
  }

  Widget _buildActionButtons() {
    if (_trade == null) return const SizedBox.shrink();

    final trade = _trade!;
    final currentUser = Supabase.instance.client.auth.currentUser;
    final isProposer = currentUser?.id == trade['proposer_id'];
    final isReceiver = currentUser?.id == trade['receiver_id'];

    return Column(
      children: [
        if (isReceiver && trade['status'] == 'pending') ...[
          // Accept/Reject buttons for pending trades
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      _isUpdating ? null : () => _updateTradeStatus('rejected'),
                  icon: const Icon(Icons.close, color: Colors.red),
                  label: const Text(
                    'Reject',
                    style: TextStyle(color: Colors.red),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.red),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed:
                      _isUpdating ? null : () => _updateTradeStatus('accepted'),
                  icon: const Icon(Icons.check, color: Colors.white),
                  label: const Text(
                    'Accept',
                    style: TextStyle(color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],
          ),
        ] else if (trade['status'] == 'accepted') ...[
          // Completion buttons for accepted trades
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed:
                  _isUpdating
                      ? null
                      : () => _showCompletionCodeDialog(isProposer),
              icon: const Icon(Icons.done_all, color: Colors.white),
              label: Text(
                isProposer
                    ? (trade['completion_code'] != null
                        ? 'Update Completion Code'
                        : 'Set Completion Code')
                    : 'Enter Completion Code',
                style: const TextStyle(color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
        ],

        if (_isUpdating) ...[
          const SizedBox(height: 16),
          const CircularProgressIndicator(),
        ],
      ],
    );
  }

  IconData _getNotificationIcon(String? type) {
    switch (type) {
      case 'trade_request':
        return Icons.swap_horiz;
      case 'trade_accepted':
        return Icons.check_circle;
      case 'trade_completed':
        return Icons.done_all;
      default:
        return Icons.notifications;
    }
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

  IconData _getItemIcon(Map<String, dynamic> item) {
    if (item['type'] == 'gift_card') return Icons.card_giftcard;
    if (item['type'] == 'time_banking') return Icons.schedule;
    return Icons.inventory_2;
  }
}
