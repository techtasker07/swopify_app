import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/database_service.dart';
import 'chat_screen.dart';

class OfferHelpScreen extends StatefulWidget {
  final Map<String, dynamic> request;

  const OfferHelpScreen({super.key, required this.request});

  @override
  State<OfferHelpScreen> createState() => _OfferHelpScreenState();
}

class _OfferHelpScreenState extends State<OfferHelpScreen> {
  final _messageController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _offerHelp() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You must be logged in to offer help')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final databaseService = DatabaseService();
      final userProfile = await databaseService.getProfile(authProvider.user!.id);
      final providerName = userProfile?['display_name'] ?? authProvider.user!.email ?? 'Unknown User';

      final requestId = widget.request['id'].toString();
      final requestTitle = widget.request['title'] ?? 'Time Request';
      // 1) Mark the request as accepted by this provider.
      await databaseService.updateTimeBankingRequest(requestId, {
        'provider_id': authProvider.user!.id,
        'provider_name': providerName,
        'status': 'accepted',
        'provider_message': _messageController.text,
      });

      // 2) Notify the requester that their time request was accepted.
      final requesterId = widget.request['requester_id'] as String?;
      if (requesterId != null && requesterId.isNotEmpty) {
        await databaseService.createTimeBankingAcceptanceNotification(
          recipientId: requesterId,
          senderName: providerName,
          requestTitle: requestTitle,
          requestId: requestId,
        );
      }

      // 3) Create or reuse a conversation so both parties can chat about this request.
      if (requesterId != null && requesterId.isNotEmpty) {
        final participants = <String>{authProvider.user!.id, requesterId}.toList();
        final initialMessage = _messageController.text.isNotEmpty
            ? _messageController.text
            : 'Hi ${widget.request['requester_name'] ?? ''}, I can help with "${widget.request['title'] ?? 'your request'}".';

        final conversationId = await databaseService.createConversation(
          participants,
          listingId: null,
          initialMessage: initialMessage,
        );

        if (mounted) {
          // Navigate directly into chat so the helper and requester can coordinate.
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => ChatScreen(conversationId: conversationId),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Help offered successfully!')),
          );
          Navigator.of(context).pop(true); // Return true to indicate success
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error offering help: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // This screen is pushed manually via Navigator from multiple entry points
    // (Time Banking screen and Dashboard bottom sheet). Wrapping it in
    // MainLayout can cause context/GoRouter issues, so we use a plain
    // Scaffold here to keep the flow lightweight and avoid freezes.
    return Scaffold(
      appBar: AppBar(
        title: const Text('Offer Help'),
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
                  Text(
                    widget.request['title'] ?? 'Time Request',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),

                  const SizedBox(height: 12),

                  Row(
                    children: [
                      const Icon(Icons.person, size: 16, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text(
                        'Requested by: ${widget.request['requester_name'] ?? 'Unknown User'}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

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
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Message Input
            TextField(
              controller: _messageController,
              decoration: InputDecoration(
                labelText: 'Message to requester (optional)',
                hintText: 'Introduce yourself and explain how you can help...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              maxLines: 4,
            ),

            const SizedBox(height: 24),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),

                const SizedBox(width: 16),

                Expanded(
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _offerHelp,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Offer Help',
                            style: TextStyle(color: Colors.white),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}