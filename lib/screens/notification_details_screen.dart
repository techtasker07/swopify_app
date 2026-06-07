import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:swop2/providers/auth_provider.dart';
import '../services/database_service.dart';
import 'time_request_details_screen.dart';

class NotificationDetailsScreen extends StatefulWidget {
  final String notificationId;

  const NotificationDetailsScreen({
    super.key,
    required this.notificationId,
  });

  @override
  State<NotificationDetailsScreen> createState() => _NotificationDetailsScreenState();
}

class _NotificationDetailsScreenState extends State<NotificationDetailsScreen> {
  Map<String, dynamic>? _notification;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNotificationDetails();
  }

  Future<void> _loadNotificationDetails() async {
    final databaseService = Provider.of<DatabaseService>(context, listen: false);

    try {
      final notification = await databaseService.getNotification(widget.notificationId);

      if (notification != null) {
        // Mark as read when viewing details
        await databaseService.markNotificationAsRead(widget.notificationId);

        final metadata = notification['metadata'] as Map<String, dynamic>? ?? {};
        final type = notification['type'] as String;

        setState(() {
          _notification = {
            'id': notification['id'].toString(),
            'type': type,
            'title': notification['title'],
            'timestamp': DateTime.parse(notification['created_at']),
            'referenceId': notification['reference_id'],
            'metadata': metadata,
            'sender': {
              'name': metadata['sender_name'] ?? 'Unknown User',
              'avatar': null,
              'rating': metadata['rating'] ?? 0.0,
            },
            'details': _buildDetailsFromMetadata(metadata, type),
            'actions': _getActionsForType(type),
          };
        });
      }
    } catch (e) {
      print('Error loading notification details: $e');
      // Show error state
    }

    setState(() => _isLoading = false);
  }

  Map<String, dynamic> _buildDetailsFromMetadata(Map<String, dynamic> metadata, String type) {
    switch (type) {
      case 'trade_request':
        return {
          'offered_item': metadata['listing_title'] ?? 'Unknown Item',
          'requested_item': metadata['requested_item'] ?? 'Unknown Item',
          'proposed_value': metadata['proposed_value'],
          'message': metadata['message'] ?? 'No additional message',
        };
      case 'new_message':
        return {
          'listing_title': metadata['listing_title'] ?? 'Unknown Listing',
          'message': metadata['message'] ?? 'New message received',
        };
      case 'trade_completed':
        return {
          'completed_date': metadata['completed_date'] != null
              ? DateTime.parse(metadata['completed_date'])
              : DateTime.now(),
          'items_traded': metadata['items_traded'] ?? [],
          'rating_given': metadata['rating_given'],
          'review': metadata['review'] ?? '',
        };
      case 'time_banking_request':
        return {
          'requested_hours': metadata['requested_hours'] ?? 0,
          'skill': metadata['skill'] ?? 'Unknown Skill',
          'description': metadata['description'] ?? '',
          'proposed_date': metadata['proposed_date'] != null
              ? DateTime.parse(metadata['proposed_date'])
              : null,
        };
      case 'time_banking':
        return {
          'request_title': metadata['request_title'] ?? 'Time Request',
          'description': metadata['description'] ?? '',
          'requested_hours': metadata['requested_hours'] ?? 0,
        };
      case 'rating_received':
        return {
          'rating': metadata['rating'] ?? 0,
          'review': metadata['review'] ?? '',
          'trade_item': metadata['trade_item'] ?? 'Unknown Item',
        };
      default:
        return {};
    }
  }

  List<String> _getActionsForType(String type) {
    switch (type) {
      case 'trade_request':
        return ['view_trade_details', 'accept', 'reject', 'continue_in_chat'];
      case 'trade_accepted':
      case 'trade_rejected':
      case 'trade_completed':
      case 'completion_code_set':
        return ['view_trade_details', 'continue_in_chat'];
      case 'new_message':
        return ['continue_in_chat', 'view_listing'];
      case 'trade_completed':
        return ['view_trade_details', 'leave_rating', 'view_profile', 'continue_in_chat'];
      case 'time_banking_request':
        return ['accept', 'decline', 'suggest_time', 'continue_in_chat'];
      case 'time_banking':
        // Creator deciding what to do after a helper has accepted.
        return ['view_request', 'decline', 'continue_in_chat'];
      case 'rating_received':
        return ['view_profile', 'thank_user', 'continue_in_chat'];
      default:
        return [];
    }
  }

  String _getTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  IconData _getNotificationIcon(String type) {
    switch (type) {
      case 'trade_request':
        return Icons.swap_horiz;
      case 'message':
        return Icons.message;
      case 'trade_completed':
        return Icons.check_circle;
      case 'time_banking':
        return Icons.access_time;
      case 'rating_received':
        return Icons.star;
      default:
        return Icons.notifications;
    }
  }

  Color _getNotificationColor(String type) {
    switch (type) {
      case 'trade_request':
        return AppColors.secondary;
      case 'message':
        return Colors.green;
      case 'trade_completed':
        return Colors.teal;
      case 'time_banking':
        return Colors.orange;
      case 'rating_received':
        return Colors.amber;
      default:
        return Colors.grey;
    }
  }

  Future<String?> _findOrCreateConversation(String otherUserId) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(context, listen: false);
    
    if (authProvider.user == null) return null;
    
    try {
      // Get all conversations for current user
      final conversations = await databaseService.getConversations(authProvider.user!.id);
      
      // Find existing conversation with the other user
      for (final conversation in conversations) {
        final participants = List<String>.from(conversation['participants'] ?? []);
        if (participants.contains(otherUserId) && participants.contains(authProvider.user!.id)) {
          return conversation['id'] as String;
        }
      }
      
      // If no existing conversation found, create a new one
      final conversationId = await databaseService.createConversation(
        [authProvider.user!.id, otherUserId],
        listingId: null,
        initialMessage: null,
      );
      
      return conversationId;
    } catch (e) {
      print('Error finding/creating conversation: $e');
      return null;
    }
  }

  Future<void> _continueInChat() async {
    final metadata = _notification?['metadata'] as Map<String, dynamic>? ?? {};
    final senderId = metadata['sender_id'] as String?;
    
    if (senderId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to find conversation')),
      );
      return;
    }
    
    // Show loading indicator
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(),
      ),
    );
    
    try {
      final conversationId = await _findOrCreateConversation(senderId);
      
      // Dismiss loading dialog
      if (mounted) Navigator.of(context).pop();
      
      if (conversationId != null) {
        // Navigate to the specific chat
        context.push('/chat/$conversationId');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to open chat')),
        );
      }
    } catch (e) {
      // Dismiss loading dialog
      if (mounted) Navigator.of(context).pop();
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error opening chat')),
      );
    }
  }

  void _handleAction(String action) {
    switch (action) {
      case 'view_trade_details':
        // Navigate to trade details screen
        final tradeId = _notification?['metadata']?['trade_id'];
        if (tradeId != null) {
          context.push('/trade-details/$tradeId');
        }
        break;
      case 'accept':
        // Navigate to accept screen
        context.go('/notification-followup/${widget.notificationId}?action=accept');
        break;
      case 'reject':
        context.go('/notification-followup/${widget.notificationId}?action=reject');
        break;
      case 'counter_offer':
        context.go('/notification-followup/${widget.notificationId}?action=counter_offer');
        break;
      case 'reply':
        context.push('/messages'); // Navigate to messages
        break;
      case 'continue_in_chat':
        _continueInChat();
        break;
      case 'view_listing':
        context.go('/listings'); // Navigate to listings
        break;
      case 'leave_rating':
        context.go('/notification-followup/${widget.notificationId}?action=leave_rating');
        break;
      case 'view_profile':
        context.go('/profile'); // Navigate to profile
        break;
      case 'thank_user':
        // Show thank you dialog
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Thank You Sent'),
            content: const Text('You\'ve sent a thank you to the user.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        break;
      case 'suggest_time':
        context.go('/notification-followup/${widget.notificationId}?action=suggest_time');
        break;
      case 'decline':
        context.go('/notification-followup/${widget.notificationId}?action=decline');
        break;
      case 'view_request':
        final notification = _notification;
        final metadata = notification?['metadata'] as Map<String, dynamic>? ?? {};
        final requestId = (metadata['request_id'] ?? notification?['referenceId'])?.toString();
        if (requestId != null && requestId.isNotEmpty) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => TimeRequestDetailsLoaderScreen(requestId: requestId),
            ),
          );
        }
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_notification == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Notification Details'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.go('/notifications'),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Notification not found',
                style: TextStyle(fontSize: 18, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => context.go('/notifications'),
                child: const Text('Back to Notifications'),
              ),
            ],
          ),
        ),
      );
    }

    final notification = _notification!;
    final type = notification['type'] as String;
    final details = notification['details'] as Map<String, dynamic>;
    final actions = notification['actions'] as List<String>;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notification Details'),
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
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.1),
                    spreadRadius: 1,
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _getNotificationColor(type).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      _getNotificationIcon(type),
                      color: _getNotificationColor(type),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notification['title'],
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                        Text(
                          _getTimeAgo(notification['timestamp']),
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Sender Info
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.1),
                    spreadRadius: 1,
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: Colors.grey[300],
                    child: Text(
                      (notification['sender']['name'] as String).substring(0, 1),
                      style: const TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notification['sender']['name'],
                          style: const TextStyle(
                            fontWeight: FontWeight.w500,
                            color: Colors.black,
                          ),
                        ),
                        Row(
                          children: [
                            const Icon(Icons.star, size: 16, color: Colors.amber),
                            const SizedBox(width: 4),
                            Text(
                              '${notification['sender']['rating']}',
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => _handleAction('view_profile'),
                    icon: const Icon(Icons.person),
                    tooltip: 'View Profile',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Details
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.1),
                    spreadRadius: 1,
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Details',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ..._buildDetailsList(details),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Actions
            if (actions.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      spreadRadius: 1,
                      blurRadius: 4,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Actions',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: actions.map((action) => ElevatedButton(
                        onPressed: () => _handleAction(action),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _getActionColor(action),
                          foregroundColor: Colors.white,
                        ),
                        child: Text(_getActionLabel(action)),
                      )).toList(),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildDetailsList(Map<String, dynamic> details) {
    final widgets = <Widget>[];

    details.forEach((key, value) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_formatKey(key)}: ',
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  color: Colors.black,
                ),
              ),
              Expanded(
                child: Text(
                  _formatValue(value),
                  style: const TextStyle(
                    color: Colors.grey,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });

    return widgets;
  }

  String _formatKey(String key) {
    return key.split('_').map((word) => word[0].toUpperCase() + word.substring(1)).join(' ');
  }

  String _formatValue(dynamic value) {
    if (value is DateTime) {
      return '${value.day}/${value.month}/${value.year}';
    }
    if (value is List) {
      return value.join(', ');
    }
    return value.toString();
  }

  String _getActionLabel(String action) {
    switch (action) {
      case 'view_trade_details':
        return 'View Trade Details';
      case 'accept':
        return 'Accept';
      case 'reject':
        return 'Reject';
      case 'counter_offer':
        return 'Counter Offer';
      case 'reply':
        return 'Reply';
      case 'continue_in_chat':
        return 'Continue in Chat';
      case 'view_listing':
        return 'View Listing';
      case 'leave_rating':
        return 'Leave Rating';
      case 'view_profile':
        return 'View Profile';
      case 'view_request':
        return 'View Request';
      case 'thank_user':
        return 'Send Thanks';
      case 'suggest_time':
        return 'Suggest Time';
      case 'decline':
        return 'Decline';
      default:
        return action;
    }
  }

  Color _getActionColor(String action) {
    switch (action) {
      case 'view_trade_details':
        return AppColors.secondary;
      case 'accept':
        return Colors.green;
      case 'reject':
      case 'decline':
        return Colors.red;
      case 'counter_offer':
      case 'suggest_time':
        return Colors.orange;
      case 'reply':
      case 'continue_in_chat':
        return AppColors.secondary;
      case 'view_listing':
      case 'view_profile':
      case 'view_request':
        return Colors.grey;
      case 'leave_rating':
        return Colors.teal;
      case 'thank_user':
        return Colors.purple;
      default:
        return AppColors.secondary;
    }
  }
}