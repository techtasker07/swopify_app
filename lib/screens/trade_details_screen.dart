import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons/heroicons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../constants/app_colors.dart';
import '../services/database_service.dart';

class TradeDetailsScreen extends StatefulWidget {
  final String tradeId;

  const TradeDetailsScreen({super.key, required this.tradeId});

  @override
  State<TradeDetailsScreen> createState() => _TradeDetailsScreenState();
}

class _TradeDetailsScreenState extends State<TradeDetailsScreen> {
  Map<String, dynamic>? _trade;
  bool _isLoading = true;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _loadTradeDetails();
  }

  Future<void> _loadTradeDetails() async {
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    try {
      final trade = await databaseService.getTradeDetails(widget.tradeId);
      setState(() {
        _trade = trade;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading trade details: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateTradeStatus(String status) async {
    if (_isUpdating) return;

    setState(() => _isUpdating = true);

    try {
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );
      await databaseService.updateTradeStatus(widget.tradeId, status);

      setState(() {
        _trade!['status'] = status;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Trade ${status.toLowerCase()} successfully!')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to update trade: $e')));
      }
    } finally {
      setState(() => _isUpdating = false);
    }
  }

  Future<void> _showConfirmationDialog(String action, String status) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text('$action Trade'),
            content: Text('Are you sure you want to $action this trade?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      action == 'Accept' ? Colors.green : Colors.red,
                ),
                child: Text(action),
              ),
            ],
          ),
    );

    if (confirmed == true) {
      await _updateTradeStatus(status);
    }
  }

  Future<void> _showCompletionCodeDialog(
    Map<String, dynamic> trade,
    bool isProposer,
  ) async {
    final TextEditingController codeController = TextEditingController();
    final hasExistingCode = trade['completion_code'] != null;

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
                if (isProposer && hasExistingCode) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.orange[50],
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'Note: Updating the code will require the receiver to enter the new code.',
                      style: TextStyle(color: Colors.orange[700], fontSize: 12),
                    ),
                  ),
                ],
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

  Future<void> _showReportDialog(Map<String, dynamic> trade) async {
    final TextEditingController reasonController = TextEditingController();

    final result = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Report Collaborator'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Please describe the issue you\'re experiencing with this trade collaboration.',
                  style: TextStyle(color: Colors.grey[600]),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: reasonController,
                  decoration: const InputDecoration(
                    labelText: 'Reason for Report',
                    hintText: 'Describe the issue...',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.report_problem),
                  ),
                  maxLines: 3,
                  maxLength: 500,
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
                  final reason = reasonController.text.trim();
                  if (reason.isNotEmpty) {
                    Navigator.of(context).pop(reason);
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                child: const Text('Submit Report'),
              ),
            ],
          ),
    );

    if (result != null) {
      await _handleReport(result);
    }
  }

  Future<void> _handleReport(String reason) async {
    if (_isUpdating) return;

    setState(() => _isUpdating = true);

    try {
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );
      await databaseService.reportTrade(widget.tradeId, reason);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Report submitted successfully. Our team will review it.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error submitting report: $e')));
      }
    } finally {
      setState(() => _isUpdating = false);
    }
  }

  Future<void> _handleCompletionCode(String code, bool isProposer) async {
    if (_isUpdating) return;

    setState(() => _isUpdating = true);

    try {
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );

      if (isProposer) {
        // Proposer sets the completion code
        await databaseService.setCompletionCode(widget.tradeId, code);

        setState(() {
          _trade!['completion_code'] = code;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Completion code set successfully!')),
          );
        }
      } else {
        // Receiver verifies the completion code
        final success = await databaseService.verifyCompletionCode(
          widget.tradeId,
          code,
        );

        if (success) {
          setState(() {
            _trade!['status'] = 'completed';
            _trade!['completed_at'] = DateTime.now().toIso8601String();
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Trade completed successfully!')),
            );
          }
        } else {
          if (mounted) {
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
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      setState(() => _isUpdating = false);
    }
  }

  Future<void> _createTradeChat() async {
    if (_isUpdating) return;

    setState(() => _isUpdating = true);

    try {
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );

      // Create or find existing conversation for this trade
      final conversationId = await databaseService.createTradeConversation(
        widget.tradeId,
      );

      // Navigate to the chat
      if (mounted) {
        context.push('/chat/$conversationId');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to create chat: $e')));
      }
    } finally {
      setState(() => _isUpdating = false);
    }
  }

  Future<void> _goToTradeChat() async {
    try {
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );

      // Find existing conversation for this trade
      final conversationId = await databaseService.findTradeConversation(
        widget.tradeId,
      );

      if (conversationId != null && mounted) {
        context.push('/chat/$conversationId');
      } else if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Chat not found')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to open chat: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_trade == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Trade Details')),
        body: const Center(
          child: Text(
            'Trade not found',
            style: TextStyle(fontSize: 18, color: Colors.grey),
          ),
        ),
      );
    }

    final trade = _trade!;
    final currentUser = Supabase.instance.client.auth.currentUser;
    final isProposer = currentUser?.id == trade['proposer_id'];
    final isReceiver = currentUser?.id == trade['receiver_id'];
    final canTakeAction =
        (isReceiver && trade['status'] == 'pending') ||
        (trade['status'] ==
            'accepted'); // Both parties can take action on accepted trades

    return Scaffold(
      appBar: AppBar(
        title: const Text('Trade Details'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status Card
            _buildStatusCard(trade),

            const SizedBox(height: 20),

            // Participants
            _buildParticipantsSection(trade),

            const SizedBox(height: 20),

            // Proposed Items
            _buildProposedItemsSection(trade),

            const SizedBox(height: 20),

            // Receiver Items (if any)
            if (trade['receiver_items'] != null &&
                (trade['receiver_items'] as List).isNotEmpty) ...[
              _buildReceiverItemsSection(trade),
              const SizedBox(height: 20),
            ],

            // Meeting Details
            _buildMeetingDetailsSection(trade),

            const SizedBox(height: 20),

            // Messages/Notes
            if (trade['message'] != null &&
                trade['message'].toString().isNotEmpty)
              _buildMessageSection(trade),

            const SizedBox(height: 20),

            // Action Buttons - Always show for pending and accepted trades
            if (trade['status'] == 'pending' ||
                trade['status'] == 'accepted') ...[
              _buildActionButtons(trade, isReceiver),
            ] else ...[
              // Debug: Show why no action buttons are displayed
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    Text(
                      'Debug Info:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Status: ${trade['status']}',
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                    Text(
                      'Is Proposer: $isProposer',
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                    Text(
                      'Is Receiver: $isReceiver',
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                    Text(
                      'Can Take Action: $canTakeAction',
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard(Map<String, dynamic> trade) {
    final status = trade['status'] ?? 'pending';
    Color statusColor;
    IconData statusIcon;
    String statusText;

    switch (status) {
      case 'accepted':
        statusColor = Colors.green;
        statusIcon = Icons.check_circle;
        statusText = 'Accepted';
        break;
      case 'rejected':
        statusColor = Colors.red;
        statusIcon = Icons.cancel;
        statusText = 'Rejected';
        break;
      case 'completed':
        statusColor = AppColors.secondary;
        statusIcon = Icons.done_all;
        statusText = 'Completed';
        break;
      case 'cancelled':
        statusColor = Colors.grey;
        statusIcon = Icons.block;
        statusText = 'Cancelled';
        break;
      default:
        statusColor = Colors.orange;
        statusIcon = Icons.schedule;
        statusText = 'Pending';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Icon(statusIcon, size: 24, color: statusColor),
          const SizedBox(height: 6),
          Text(
            statusText,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: statusColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Trade #${trade['id']}',
            style: TextStyle(fontSize: 10, color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  Widget _buildParticipantsSection(Map<String, dynamic> trade) {
    final currentUser = Supabase.instance.client.auth.currentUser;
    final isProposer = currentUser?.id == trade['proposer_id'];

    final proposerName = trade['proposer_name'] ?? 'Unknown User';
    final receiverName = trade['receiver_name'] ?? 'Unknown User';
    final proposerAvatar = trade['proposer_avatar'];
    final receiverAvatar = trade['receiver_avatar'];
    final proposerId = trade['proposer_id'];
    final receiverId = trade['receiver_id'];

    return Container(
      padding: const EdgeInsets.all(16),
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
          // Title with music note icon
          Row(mainAxisAlignment: MainAxisAlignment.center),

          const SizedBox(height: 14),

          // Music duo style layout
          Row(
            children: [
              // Proposer (Left side)
              Expanded(
                child: _buildMusicDuoParticipant(
                  name: proposerName,
                  avatarUrl: proposerAvatar,
                  userId: proposerId,
                  isCurrentUser: isProposer,
                  role: 'Proposer',
                  color: AppColors.secondary,
                ),
              ),

              // "FT" connector in the middle
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  children: [
                    // Connecting lines
                    Container(
                      height: 2,
                      width: 32,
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
                    // FT badge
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
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.secondary.withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Text(
                        'FT',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Connecting lines
                    Container(
                      height: 2,
                      width: 32,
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

              // Receiver (Right side)
              Expanded(
                child: _buildMusicDuoParticipant(
                  name: receiverName,
                  avatarUrl: receiverAvatar,
                  userId: receiverId,
                  isCurrentUser: !isProposer,
                  role: 'Receiver',
                  color: Colors.purple,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Trade collaboration subtitle
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🤝', style: TextStyle(fontSize: 10)),
                const SizedBox(width: 8),
                Text(
                  'Trading Collaboration',
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.grey[700],
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMusicDuoParticipant({
    required String name,
    String? avatarUrl,
    String? userId,
    required bool isCurrentUser,
    required String role,
    required Color color,
  }) {
    return Column(
      children: [
        // Avatar with glow effect
        Stack(
          children: [
            // Glow effect
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.4),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
              ),
            ),
            // Avatar
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: color.withOpacity(0.5), width: 3),
                gradient:
                    avatarUrl == null
                        ? LinearGradient(
                          colors: [
                            color.withOpacity(0.3),
                            color.withOpacity(0.7),
                          ],
                        )
                        : null,
              ),
              child: ClipOval(
                child:
                    avatarUrl != null
                        ? Image.network(
                          avatarUrl,
                          width: 80,
                          height: 80,
                          fit: BoxFit.cover,
                          errorBuilder:
                              (context, error, stackTrace) => Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      color.withOpacity(0.3),
                                      color.withOpacity(0.7),
                                    ],
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    name.substring(0, 1).toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                        )
                        : Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                color.withOpacity(0.3),
                                color.withOpacity(0.7),
                              ],
                            ),
                          ),
                          child: Center(
                            child: Text(
                              name.substring(0, 1).toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
              ),
            ),
            // "You" indicator for current user
            if (isCurrentUser)
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Text(
                    'YOU',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),

        const SizedBox(height: 12),

        // Name
        Text(
          name,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),

        const SizedBox(height: 4),

        // Role badge
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.5)),
          ),
          child: Text(
            role,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),

        const SizedBox(height: 8),

        // View profile button
        if (userId != null)
          GestureDetector(
            onTap: () => context.push('/user-profile/$userId'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: color.withOpacity(0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.person, size: 14, color: color),
                  const SizedBox(width: 4),
                  Text(
                    'View Profile',
                    style: TextStyle(
                      fontSize: 12,
                      color: color,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildProposedItemsSection(Map<String, dynamic> trade) {
    final proposerItems = trade['proposer_items'] as List<dynamic>? ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Proposed Items',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),

        if (proposerItems.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'No items specified',
              style: TextStyle(color: Colors.grey),
            ),
          )
        else
          ...proposerItems.map((item) => _buildItemCard(item)),
      ],
    );
  }

  Widget _buildItemCard(Map<String, dynamic> item) {
    final isListing = item['listing_id'] != null;
    final isGiftCard = item['type'] == 'gift_card';
    final isTimeBank = item['type'] == 'time_banking';

    // Handle items from trade_items table vs JSONB items
    final title = item['title'] ?? 'Unknown Item';
    final description = item['description'];
    final estimatedValue = item['estimated_value'];
    final condition = item['condition'];
    final category = item['category'];
    final amount = item['amount']; // for gift cards
    final hours = item['hours']; // for time banking

    // If this item has a linked listing, get listing details
    final listing = item['listing'];
    final listingTitle = listing?['title'];
    final listingCategory = listing?['category'];
    final listingImages = listing?['images'] as List?;
    final primaryImage = listingImages?.firstWhere(
      (img) => img['is_primary'] == true,
      orElse:
          () => listingImages.isNotEmpty == true ? listingImages.first : null,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          // Image or Icon
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _getItemTypeColor(item).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child:
                primaryImage != null
                    ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        primaryImage['url'],
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        errorBuilder:
                            (context, error, stackTrace) => Icon(
                              _getItemTypeIcon(item),
                              color: _getItemTypeColor(item),
                            ),
                      ),
                    )
                    : Icon(
                      _getItemTypeIcon(item),
                      color: _getItemTypeColor(item),
                    ),
          ),

          const SizedBox(width: 12),

          // Item details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  listingTitle ?? title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                if (description != null)
                  Text(
                    description,
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (listingCategory != null || category != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          listingCategory ?? category ?? '',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    if (condition != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondary.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          condition,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                    if (estimatedValue != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        '₦${_formatPrice(estimatedValue)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    if (isGiftCard && amount != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        '₦${_formatPrice(amount)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Colors.green,
                        ),
                      ),
                    ],
                    if (isTimeBank && hours != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        '$hours hours',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.secondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          // Navigate to listing if available
          if (isListing && item['listing_id'] != null)
            IconButton(
              onPressed: () => context.push('/listing/${item['listing_id']}'),
              icon: const HeroIcon(
                HeroIcons.arrowTopRightOnSquare,
                style: HeroIconStyle.outline,
              ),
              tooltip: 'View Listing',
            ),
        ],
      ),
    );
  }

  Widget _buildReceiverItemsSection(Map<String, dynamic> trade) {
    final receiverItems = trade['receiver_items'] as List<dynamic>? ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Receiver Items',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),

        if (receiverItems.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'No items specified',
              style: TextStyle(color: Colors.grey),
            ),
          )
        else
          ...receiverItems.map((item) => _buildItemCard(item)),
      ],
    );
  }

  Widget _buildMeetingDetailsSection(Map<String, dynamic> trade) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Trade Information',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey[200]!),
          ),
          child: Column(
            children: [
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

              // Show meeting time if specified
              if (trade['meeting_time'] != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const HeroIcon(
                      HeroIcons.clock,
                      style: HeroIconStyle.outline,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Meeting Time:',
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _formatDateTime(trade['meeting_time']),
                        style: TextStyle(color: Colors.grey[700]),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMessageSection(Map<String, dynamic> trade) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Message',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.secondary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.secondary.withOpacity(0.3)),
          ),
          child: Text(
            trade['message'],
            style: const TextStyle(fontSize: 14, height: 1.5),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons(Map<String, dynamic> trade, bool isReceiver) {
    if (trade['status'] != 'pending' && trade['status'] != 'accepted') {
      return const SizedBox.shrink();
    }

    final currentUser = Supabase.instance.client.auth.currentUser;
    final isProposer = currentUser?.id == trade['proposer_id'];

    return Column(
      children: [
        if (isReceiver && trade['status'] == 'pending') ...[
          // Receiver can accept or reject
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      _isUpdating
                          ? null
                          : () => _showConfirmationDialog('Reject', 'rejected'),
                  icon: const Icon(Icons.close, color: Colors.red),
                  label: const Text(
                    'Reject',
                    style: TextStyle(color: Colors.red),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.red),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed:
                      _isUpdating
                          ? null
                          : () => _showConfirmationDialog('Accept', 'accepted'),
                  icon: const Icon(Icons.check, color: Colors.white),
                  label: const Text(
                    'Accept',
                    style: TextStyle(color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Create chat button for receiver on pending trades
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _isUpdating ? null : _createTradeChat,
              icon: const Icon(
                Icons.chat_bubble_outline,
                color: AppColors.secondary,
              ),
              label: const Text(
                'Create Chat for Trade',
                style: TextStyle(color: AppColors.secondary),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.secondary),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ] else if (trade['status'] == 'accepted') ...[
          // Accepted trade actions
          Column(
            children: [
              // Mark as Completed button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed:
                      _isUpdating
                          ? null
                          : () => _showCompletionCodeDialog(trade, isProposer),
                  icon: const Icon(Icons.done_all, color: Colors.white),
                  label: Text(
                    _getCompletionButtonText(trade, isProposer),
                    style: const TextStyle(color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Chat button for both parties when trade is accepted
              // This will show "Create Chat" or "Go to Chat" based on whether chat exists
              _buildChatButton(),

              const SizedBox(height: 12),

              // Report Collaborator button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed:
                      _isUpdating ? null : () => _showReportDialog(trade),
                  icon: const Icon(Icons.report_problem, color: Colors.orange),
                  label: const Text(
                    'Report Collaborator',
                    style: TextStyle(color: Colors.orange),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.orange),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),

              // Show completion code status if exists
              if (trade['completion_code'] != null) ...[
                const SizedBox(height: 16),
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
                      Icon(Icons.info, color: AppColors.secondary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isProposer
                              ? 'Completion code set. Waiting for receiver to confirm.'
                              : 'Proposer has set completion code. Enter the code to complete trade.',
                          style: TextStyle(
                            color: AppColors.secondary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],

        if (_isUpdating)
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: CircularProgressIndicator(),
          ),
      ],
    );
  }

  // New method to build the appropriate chat button based on whether chat exists
  Widget _buildChatButton() {
    return FutureBuilder<String?>(
      future: _checkIfChatExists(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: null,
              icon: const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              label: const Text(
                'Checking chat...',
                style: TextStyle(color: Colors.grey),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.grey),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          );
        }

        final chatExists = snapshot.data != null;

        return SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed:
                _isUpdating
                    ? null
                    : (chatExists ? _goToTradeChat : _createTradeChat),
            icon: Icon(
              chatExists ? Icons.chat : Icons.chat_bubble_outline,
              color: AppColors.secondary,
            ),
            label: Text(
              chatExists ? 'Go to Chat' : 'Create Chat for Trade',
              style: const TextStyle(color: AppColors.secondary),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.secondary),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        );
      },
    );
  }

  // Helper method to check if chat exists for this trade
  Future<String?> _checkIfChatExists() async {
    try {
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );
      return await databaseService.findTradeConversation(widget.tradeId);
    } catch (e) {
      debugPrint('Error checking if chat exists: $e');
      return null;
    }
  }

  String _getCompletionButtonText(Map<String, dynamic> trade, bool isProposer) {
    final hasCompletionCode = trade['completion_code'] != null;

    if (isProposer) {
      return hasCompletionCode
          ? 'Update Completion Code'
          : 'Set Completion Code';
    } else {
      return hasCompletionCode ? 'Enter Completion Code' : 'Mark as Completed';
    }
  }

  Color _getItemTypeColor(Map<String, dynamic> item) {
    if (item['type'] == 'gift_card') return Colors.green;
    if (item['type'] == 'time_banking') return AppColors.secondary;
    return Colors.orange;
  }

  IconData _getItemTypeIcon(Map<String, dynamic> item) {
    if (item['type'] == 'gift_card') return Icons.card_giftcard;
    if (item['type'] == 'time_banking') return Icons.schedule;
    return Icons.inventory_2;
  }

  String _formatPrice(dynamic price) {
    if (price == null) return '0';
    if (price is num) {
      return price
          .toStringAsFixed(0)
          .replaceAllMapped(
            RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
            (Match m) => '${m[1]},',
          );
    }
    return price.toString();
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

  String _formatDateTime(String? dateTimeString) {
    if (dateTimeString == null) return 'Not specified';

    try {
      final dateTime = DateTime.parse(dateTimeString);
      final now = DateTime.now();
      final difference = dateTime.difference(now);

      // Format: "Jan 15, 2024 at 2:30 PM"
      final months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      final month = months[dateTime.month - 1];
      final day = dateTime.day;
      final year = dateTime.year;
      final hour =
          dateTime.hour > 12
              ? dateTime.hour - 12
              : (dateTime.hour == 0 ? 12 : dateTime.hour);
      final minute = dateTime.minute.toString().padLeft(2, '0');
      final period = dateTime.hour >= 12 ? 'PM' : 'AM';

      String dateStr = '$month $day, $year at $hour:$minute $period';

      if (difference.inDays > 0) {
        dateStr +=
            ' (in ${difference.inDays} day${difference.inDays > 1 ? 's' : ''})';
      } else if (difference.inDays < 0) {
        final pastDays = -difference.inDays;
        dateStr += ' ($pastDays day${pastDays > 1 ? 's' : ''} ago)';
      }

      return dateStr;
    } catch (e) {
      return 'Invalid date';
    }
  }
}
