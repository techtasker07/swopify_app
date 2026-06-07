import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/database_service.dart';
import 'messaging_screen.dart';

class TimeRequestDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> request;

  const TimeRequestDetailsScreen({super.key, required this.request});

  @override
  State<TimeRequestDetailsScreen> createState() => _TimeRequestDetailsScreenState();
}

class _TimeRequestDetailsScreenState extends State<TimeRequestDetailsScreen> {
  bool _isCompleting = false;
  bool _isReopening = false;

  Future<void> _grantAcceptance() async {
    setState(() => _isCompleting = true);

    try {
      final databaseService = DatabaseService();
      await databaseService.updateTimeBankingRequest(widget.request['id'].toString(), {
        'status': 'completed',
        'completed_at': DateTime.now().toIso8601String(),
      });

      // Create transaction record for the provider (earned hours)
      if (widget.request['provider_id'] != null) {
        await databaseService.createTimeBankingTransaction({
          'user_id': widget.request['provider_id'],
          'transaction_type': 'earned',
          'hours': widget.request['hours_requested'],
          'description': 'Completed time banking request: ${widget.request['title']}',
          'related_user_id': widget.request['requester_id'],
        });
      }

      // Create transaction record for the requester (spent hours)
      await databaseService.createTimeBankingTransaction({
        'user_id': widget.request['requester_id'],
        'transaction_type': 'spent',
        'hours': widget.request['hours_requested'],
        'description': 'Time banking request completed: ${widget.request['title']}',
        'related_user_id': widget.request['provider_id'],
      });

      // Update the local state to reflect completion
      setState(() {
        widget.request['status'] = 'completed';
        widget.request['completed_at'] = DateTime.now().toIso8601String();
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Request completed successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error completing request: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCompleting = false);
      }
    }
  }

  Future<void> _goToMessages() async {
    // Navigate to the messages screen where user can see all conversations
    // and choose which chat to open manually
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const MessagingScreen(),
      ),
    );
  }

  Future<void> _reopenRequest() async {
    setState(() => _isReopening = true);

    try {
      final databaseService = DatabaseService();
      await databaseService.updateTimeBankingRequest(widget.request['id'].toString(), {
        'status': 'open',
        'provider_id': null,
        'provider_name': null,
        'provider_message': null,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Request reopened and available to others again.')),
        );
        Navigator.of(context).pop(true); // Return true to indicate success
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error reopening request: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isReopening = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final isRequester = authProvider.user?.id == widget.request['requester_id'];
    final isProvider = authProvider.user?.id == widget.request['provider_id'];
    final status = widget.request['status'] ?? 'open';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Request Details'),
        backgroundColor: AppColors.secondary,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Request Details Card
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.request['title'] ?? 'Time Request',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: _getStatusColor(status),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            status,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    if (isRequester) ...[
                      Row(
                        children: [
                          const Icon(Icons.person, size: 16, color: Colors.grey),
                          const SizedBox(width: 4),
                          Text(
                            'Provider: ${widget.request['provider_name'] ?? 'Not assigned'}',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ] else if (isProvider) ...[
                      Row(
                        children: [
                          const Icon(Icons.person, size: 16, color: Colors.grey),
                          const SizedBox(width: 4),
                          Text(
                            'Requester: ${widget.request['requester_name'] ?? 'Unknown User'}',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],

                    Row(
                      children: [
                        const Icon(Icons.location_on, size: 16, color: Colors.grey),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            widget.request['location'] ?? 'Unknown location',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    Row(
                      children: [
                        const Icon(Icons.access_time, size: 16, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text(
                          '${widget.request['hours_requested'] ?? 0} hours requested',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        widget.request['category'] ?? 'General',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black,
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    Text(
                      widget.request['description'] ?? 'No description',
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.black87,
                      ),
                    ),

                    if (widget.request['provider_message'] != null && widget.request['provider_message'].isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.secondary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Provider\'s Message:',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.request['provider_message'],
                              style: const TextStyle(
                                fontSize: 14,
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

              const SizedBox(height: 24),

              // Action Buttons
              if (status == 'accepted' && isRequester) ...[
                // Only show buttons for the requester
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isCompleting ? null : _grantAcceptance,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: _isCompleting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Grant Acceptance',
                                style: TextStyle(color: Colors.white),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isReopening ? null : _reopenRequest,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: _isReopening
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Not interested / Reopen'),
                      ),
                    ),
                  ],
                ),
              ] else if (status == 'accepted' && isProvider) ...[
                // Provider sees a message that they're waiting for requester's acceptance
                const Center(
                  child: Text(
                    'Waiting for requester to grant acceptance...',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.orange,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ] else if (status == 'open' && isRequester) ...[
                const Center(
                  child: Text(
                    'Waiting for someone to offer help...',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey,
                    ),
                  ),
                ),
              ] else if (status == 'completed') ...[
                Column(
                  children: [
                    const Center(
                      child: Text(
                        'This request has been completed.',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.green,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _goToMessages,
                        icon: const Icon(Icons.message, color: Colors.white),
                        label: const Text('Go to Messages', style: TextStyle(color: Colors.white)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.secondary,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'accepted':
        return Colors.green;
      case 'completed':
        return AppColors.secondary;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }
}

/// Lightweight loader screen used when opening a time request from a notification.
class TimeRequestDetailsLoaderScreen extends StatelessWidget {
  final String requestId;

  const TimeRequestDetailsLoaderScreen({super.key, required this.requestId});

  @override
  Widget build(BuildContext context) {
    final databaseService = Provider.of<DatabaseService>(context, listen: false);

    return FutureBuilder<Map<String, dynamic>?>(
      future: databaseService.getTimeBankingRequestById(requestId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (!snapshot.hasData || snapshot.data == null) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Request Details'),
            ),
            body: const Center(
              child: Text('This time request could not be found.'),
            ),
          );
        }

        return TimeRequestDetailsScreen(request: snapshot.data!);
      },
    );
  }
}
