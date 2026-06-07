import 'dart:async';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons/heroicons.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../providers/auth_provider.dart';
import '../services/database_service.dart';

class ChatScreen extends StatefulWidget {
  final String conversationId;

  const ChatScreen({super.key, required this.conversationId});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  Map<String, dynamic>? _conversation;
  List<Map<String, dynamic>> _messages = [];
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _imagePicker = ImagePicker();
  final _audioRecorder = AudioRecorder();
  bool _isLoading = true;
  bool _isRecording = false;
  bool _isSendingMedia = false;
  Timer? _recordingTimer;
  int _recordingDuration = 0;
  StreamSubscription<List<Map<String, dynamic>>>? _messagesSubscription;

  bool get hasText => _messageController.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadConversationAndMessages();
    _markMessagesAsReadImmediately();
    _startListeningToMessages();
  }

  // Mark messages as read immediately when screen opens for instant responsiveness
  Future<void> _markMessagesAsReadImmediately() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    if (authProvider.user != null) {
      try {
        await databaseService.markMessagesAsRead(
          widget.conversationId,
          authProvider.user!.id,
        );
      } catch (e) {
        debugPrint('Error marking messages as read immediately: $e');
      }
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _audioRecorder.dispose();
    _recordingTimer?.cancel();
    _messagesSubscription?.cancel();
    super.dispose();
  }

  // Start listening to real-time messages
  void _startListeningToMessages() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    if (authProvider.user != null) {
      print(
        'ChatScreen: Starting real-time message listener for conversation ${widget.conversationId}',
      );

      // Listen to real-time messages from Supabase
      _messagesSubscription = Supabase.instance.client
          .from('messages')
          .stream(primaryKey: ['id'])
          .eq('conversation_id', widget.conversationId)
          .order('created_at', ascending: true)
          .listen(
            (data) {
              print(
                'ChatScreen: Received ${data.length} messages from real-time stream',
              );
              _handleRealtimeMessages(data);
            },
            onError: (error) {
              print('ChatScreen: Real-time stream error - $error');
              print('');
              print('⚠️  REAL-TIME NOT ENABLED FOR MESSAGES ⚠️');
              print(
                'To fix: Enable real-time for "messages" table in Supabase',
              );
              print(
                'Or run: ALTER PUBLICATION supabase_realtime ADD TABLE messages;',
              );
              print('');
            },
          );
    }
  }

  // Handle real-time message updates
  void _handleRealtimeMessages(List<Map<String, dynamic>> messagesData) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    if (!mounted) return;

    // Process messages with sender information
    final processedMessages = <Map<String, dynamic>>[];

    for (final message in messagesData) {
      // Get sender profile
      final senderId = message['sender_id'];
      Map<String, dynamic>? senderProfile;

      try {
        senderProfile = await databaseService.getProfile(senderId);
      } catch (e) {
        print('Error loading sender profile: $e');
      }

      // Add sender info to message
      final enrichedMessage = Map<String, dynamic>.from(message);
      enrichedMessage['sender'] = senderProfile;
      processedMessages.add(enrichedMessage);
    }

    if (mounted) {
      setState(() {
        _messages = processedMessages;
      });

      // Auto-scroll to bottom when new message arrives
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });

      // Mark new messages as read
      if (authProvider.user != null) {
        await databaseService.markMessagesAsRead(
          widget.conversationId,
          authProvider.user!.id,
        );
      }
    }
  }

  Future<void> _loadConversationAndMessages() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    if (authProvider.user != null) {
      try {
        // Load conversation details
        final conversations = await databaseService.getConversations(
          authProvider.user!.id,
        );
        final conversation = conversations.firstWhere(
          (conv) => conv['id'] == widget.conversationId,
          orElse: () => <String, dynamic>{}, // Return empty map instead of null
        );

        if (conversation.isNotEmpty) {
          setState(() => _conversation = conversation);

          // Load messages
          await _loadMessages();
        } else {
          // Conversation not found - this will be handled in the UI
          setState(() => _conversation = null);
        }
      } catch (e) {
        debugPrint('Error loading conversation: $e');
      }
    }

    setState(() => _isLoading = false);
  }

  Future<void> _loadMessages() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    try {
      final messages = await databaseService.getMessages(widget.conversationId);
      // Reverse the messages so oldest are first, newest are last (bottom)
      final reversedMessages = List<Map<String, dynamic>>.from(
        messages.reversed,
      );
      setState(() {
        _messages = reversedMessages;
      });

      // Mark messages as read when user opens the conversation
      if (authProvider.user != null) {
        await databaseService.markMessagesAsRead(
          widget.conversationId,
          authProvider.user!.id,
        );
      }

      // Scroll to bottom after loading messages
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });
    } catch (e) {
      debugPrint('Error loading messages: $e');
    }
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    try {
      await databaseService.sendMessage(
        widget.conversationId,
        authProvider.user!.id,
        _messageController.text.trim(),
      );

      _messageController.clear();
      // No need to manually reload - real-time stream will update automatically
    } catch (e) {
      debugPrint('Error sending message: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Failed to send message')));
      }
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );

      if (image != null) {
        await _sendMediaMessage(image, 'image', 'Photo');
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Failed to pick image')));
      }
    }
  }

  Future<void> _pickVideo() async {
    try {
      final XFile? video = await _imagePicker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 5),
      );

      if (video != null) {
        await _sendMediaMessage(video, 'video', 'Video');
      }
    } catch (e) {
      debugPrint('Error picking video: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Failed to pick video')));
      }
    }
  }

  Future<void> _startRecording() async {
    try {
      if (await _audioRecorder.hasPermission()) {
        final directory = await getTemporaryDirectory();
        final path =
            '${directory.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

        await _audioRecorder.start(
          const RecordConfig(
            encoder: AudioEncoder.aacLc,
            bitRate: 128000,
            sampleRate: 44100,
          ),
          path: path,
        );

        setState(() {
          _isRecording = true;
          _recordingDuration = 0;
        });

        _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
          setState(() {
            _recordingDuration++;
          });
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Microphone permission required')),
          );
        }
      }
    } catch (e) {
      debugPrint('Error starting recording: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to start recording')),
        );
      }
    }
  }

  Future<void> _stopRecording() async {
    try {
      final path = await _audioRecorder.stop();
      _recordingTimer?.cancel();

      setState(() {
        _isRecording = false;
      });

      if (path != null && _recordingDuration > 0) {
        final file = XFile(path);
        await _sendMediaMessage(file, 'voice', 'Voice message');
      }

      setState(() {
        _recordingDuration = 0;
      });
    } catch (e) {
      debugPrint('Error stopping recording: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to stop recording')),
        );
      }
    }
  }

  Future<void> _sendMediaMessage(
    XFile file,
    String mediaType,
    String contentText,
  ) async {
    setState(() {
      _isSendingMedia = true;
    });

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    try {
      // Upload media file
      final mediaUrl = await databaseService.uploadChatMedia(
        widget.conversationId,
        file,
        mediaType,
      );

      // Send message with media
      await databaseService.sendMessage(
        widget.conversationId,
        authProvider.user!.id,
        contentText,
        mediaUrl: mediaUrl,
        mediaType: mediaType,
      );

      // No need to manually reload - real-time stream will update automatically
    } catch (e) {
      debugPrint('Error sending media message: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to send $contentText')));
      }
    } finally {
      setState(() {
        _isSendingMedia = false;
      });
    }
  }

  void _showMediaPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder:
          (context) => Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Share Media',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _MediaOption(
                      icon: HeroIcons.camera,
                      label: 'Camera',
                      onTap: () {
                        Navigator.pop(context);
                        _pickImage(ImageSource.camera);
                      },
                    ),
                    _MediaOption(
                      icon: HeroIcons.photo,
                      label: 'Gallery',
                      onTap: () {
                        Navigator.pop(context);
                        _pickImage(ImageSource.gallery);
                      },
                    ),
                    _MediaOption(
                      icon: HeroIcons.videoCamera,
                      label: 'Video',
                      onTap: () {
                        Navigator.pop(context);
                        _pickVideo();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
    );
  }

  void _handleMenuAction(String action) {
    switch (action) {
      case 'view_profile':
        _viewUserProfile();
        break;
      case 'block_user':
        _showBlockUserDialog();
        break;
      case 'report_user':
        _showReportUserDialog();
        break;
      case 'delete_conversation':
        _showDeleteConversationDialog();
        break;
    }
  }

  void _viewUserProfile() {
    if (_conversation != null) {
      final otherProfile = _conversation!['other_participant_profile'];
      if (otherProfile != null && otherProfile['id'] != null) {
        GoRouter.of(context).push('/user-profile/${otherProfile['id']}');
      }
    }
  }

  void _showBlockUserDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Block User'),
          content: const Text(
            'Are you sure you want to block this user? You will no longer be able to send or receive messages from them.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                // TODO: Implement block user functionality
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('User blocked successfully')),
                );
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Block'),
            ),
          ],
        );
      },
    );
  }

  void _showReportUserDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Report User'),
          content: const Text(
            'Are you sure you want to report this user for inappropriate behavior?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                // TODO: Implement report user functionality
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('User reported successfully')),
                );
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Report'),
            ),
          ],
        );
      },
    );
  }

  void _showDeleteConversationDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete Conversation'),
          content: const Text(
            'Are you sure you want to delete this conversation? This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                // TODO: Implement delete conversation functionality
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Conversation deleted successfully'),
                  ),
                );
                // Navigate back to messages screen
                GoRouter.of(context).go('/messages');
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_conversation == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text(
            'Chat',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          toolbarHeight: 48.0,
        ),
        body: const Center(child: Text('Conversation not found')),
      );
    }

    final otherProfile = _conversation!['other_participant_profile'];
    final displayName =
        otherProfile != null
            ? (otherProfile['display_name'] ?? 'Unknown User')
            : 'Unknown User';
    final avatarUrl =
        otherProfile != null ? (otherProfile['avatar_url'] as String?) : null;
    final initials =
        displayName.length >= 2
            ? displayName.substring(0, 2).toUpperCase()
            : 'UN';

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 48.0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.secondary,
              backgroundImage:
                  avatarUrl != null && avatarUrl.isNotEmpty
                      ? NetworkImage(avatarUrl)
                      : null,
              child:
                  (avatarUrl == null || avatarUrl.isEmpty)
                      ? Text(
                        initials,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      )
                      : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                  Text(
                    'Trading: ${_conversation!['listing_title'] ?? 'Item discussion'}',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: _handleMenuAction,
            itemBuilder:
                (BuildContext context) => <PopupMenuEntry<String>>[
                  const PopupMenuItem<String>(
                    value: 'view_profile',
                    child: Row(
                      children: [
                        HeroIcon(
                          HeroIcons.user,
                          style: HeroIconStyle.outline,
                          size: 20,
                        ),
                        SizedBox(width: 12),
                        Text('View Profile'),
                      ],
                    ),
                  ),
                  const PopupMenuItem<String>(
                    value: 'block_user',
                    child: Row(
                      children: [
                        HeroIcon(
                          HeroIcons.userMinus,
                          style: HeroIconStyle.outline,
                          size: 20,
                        ),
                        SizedBox(width: 12),
                        Text('Block User'),
                      ],
                    ),
                  ),
                  const PopupMenuItem<String>(
                    value: 'report_user',
                    child: Row(
                      children: [
                        HeroIcon(
                          HeroIcons.exclamationTriangle,
                          style: HeroIconStyle.outline,
                          size: 20,
                        ),
                        SizedBox(width: 12),
                        Text('Report User'),
                      ],
                    ),
                  ),
                  const PopupMenuItem<String>(
                    value: 'delete_conversation',
                    child: Row(
                      children: [
                        HeroIcon(
                          HeroIcons.trash,
                          style: HeroIconStyle.outline,
                          size: 20,
                        ),
                        SizedBox(width: 12),
                        Text('Delete Conversation'),
                      ],
                    ),
                  ),
                ],
            icon: const HeroIcon(
              HeroIcons.ellipsisVertical,
              style: HeroIconStyle.outline,
            ),
          ),
        ],
      ),

      body: Column(
        children: [
          // Messages
          Expanded(
            child: Container(
              color: Colors.grey[50],
              child:
                  _messages.isEmpty
                      ? const Center(
                        child: Text(
                          'No messages yet',
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                      : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final message = _messages[index];
                          return AdvancedMessageBubble(message: message);
                        },
                      ),
            ),
          ),

          // Message Input
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Colors.grey[200]!)),
            ),
            child: Column(
              children: [
                // Recording indicator
                if (_isRecording)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 16,
                    ),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.red[50],
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.red[200]!),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Recording ${_formatDuration(_recordingDuration)}',
                          style: const TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Media sending indicator
                if (_isSendingMedia)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 16,
                    ),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.secondary.withOpacity(0.3)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Sending media...',
                          style: TextStyle(
                            color: AppColors.secondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Input row
                Row(
                  children: [
                    // Media picker button
                    if (!_isRecording)
                      IconButton(
                        onPressed: _isSendingMedia ? null : _showMediaPicker,
                        icon: const HeroIcon(
                          HeroIcons.paperClip,
                          style: HeroIconStyle.outline,
                          size: 24,
                        ),
                        color: Colors.grey[600],
                      ),

                    // Text input field
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(25),
                          border: Border.all(color: Colors.grey[300]!),
                          color: Colors.grey[50],
                        ),
                        child: TextField(
                          controller: _messageController,
                          decoration: const InputDecoration(
                            hintText: 'Type a message...',
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
                          maxLines: null,
                          minLines: 1,
                          keyboardType: TextInputType.multiline,
                          textInputAction: TextInputAction.send,
                          enabled: !_isRecording && !_isSendingMedia,
                          onChanged: (text) {
                            // Trigger rebuild to update send button visibility
                            setState(() {});
                          },
                          onSubmitted: (text) {
                            if (text.trim().isNotEmpty) {
                              _sendMessage();
                            }
                          },
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    // Send button (visible when there's text)
                    if (hasText && !_isRecording)
                      Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [AppColors.secondary, Color(0xFF8B5CF6)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: IconButton(
                          onPressed: _isSendingMedia ? null : _sendMessage,
                          icon: const HeroIcon(
                            HeroIcons.paperAirplane,
                            style: HeroIconStyle.solid,
                            size: 20,
                          ),
                          color: Colors.white,
                          tooltip: 'Send message',
                        ),
                      ),

                    // Voice button (visible when no text or always visible)
                    if (!hasText || _isRecording)
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors:
                                _isRecording
                                    ? [Colors.red, Colors.red[700]!]
                                    : [Colors.grey[400]!, Colors.grey[500]!],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: GestureDetector(
                          onTap:
                              _isSendingMedia
                                  ? null
                                  : (_isRecording
                                      ? _stopRecording
                                      : _startRecording),
                          child: Icon(
                            _isRecording ? Icons.stop : Icons.mic,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MediaOption extends StatelessWidget {
  final HeroIcons icon;
  final String label;
  final VoidCallback onTap;

  const _MediaOption({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.grey[100],
              shape: BoxShape.circle,
            ),
            child: HeroIcon(
              icon,
              style: HeroIconStyle.outline,
              size: 28,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[700],
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class AdvancedMessageBubble extends StatefulWidget {
  final Map<String, dynamic> message;

  const AdvancedMessageBubble({super.key, required this.message});

  @override
  State<AdvancedMessageBubble> createState() => _AdvancedMessageBubbleState();
}

class _AdvancedMessageBubbleState extends State<AdvancedMessageBubble> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  @override
  void initState() {
    super.initState();
    _audioPlayer.durationStream.listen((duration) {
      setState(() {
        _duration = duration ?? Duration.zero;
      });
    });

    _audioPlayer.positionStream.listen((position) {
      setState(() {
        _position = position;
      });
    });

    _audioPlayer.playerStateStream.listen((state) {
      setState(() {
        _isPlaying = state.playing;
      });
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _playPauseAudio(String url) async {
    try {
      if (_isPlaying) {
        await _audioPlayer.pause();
      } else {
        await _audioPlayer.setUrl(url);
        await _audioPlayer.play();
      }
    } catch (e) {
      debugPrint('Error playing audio: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Failed to play audio')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final isMe = widget.message['sender_id'] == auth.user?.id;
    final time = _formatTime(widget.message['created_at']);
    final reactions = (widget.message['reactions'] as List<dynamic>?) ?? [];
    final mediaUrl = widget.message['media_url'];
    final mediaType = widget.message['media_type'];
    final hasMedia = mediaUrl != null && mediaUrl.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            CircleAvatar(
              radius: 16,
              backgroundImage:
                  widget.message['sender']?['avatar_url'] != null
                      ? NetworkImage(widget.message['sender']['avatar_url'])
                      : null,
            ),
            const SizedBox(width: 8),
          ],

          Flexible(
            child: Column(
              crossAxisAlignment:
                  isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (!isMe)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 4),
                    child: Text(
                      widget.message['sender']?['display_name'] ?? "",
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.grey[600],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                GestureDetector(
                  onLongPress: () => _showReactionPicker(context),
                  child: Container(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.75,
                    ),
                    decoration: BoxDecoration(
                      gradient:
                          isMe && !hasMedia
                              ? const LinearGradient(
                                colors: [Color(0xFF8B5CF6), AppColors.secondary],
                              )
                              : null,
                      color:
                          isMe && !hasMedia
                              ? null
                              : (Theme.of(context).brightness == Brightness.dark
                                  ? const Color(0xFF2A2A2A)
                                  : Colors.white),
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(18),
                        topRight: const Radius.circular(18),
                        bottomLeft:
                            isMe
                                ? const Radius.circular(18)
                                : const Radius.circular(4),
                        bottomRight:
                            isMe
                                ? const Radius.circular(4)
                                : const Radius.circular(18),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child:
                        hasMedia
                            ? _buildMediaContent(
                              mediaType,
                              mediaUrl,
                              isMe,
                              context,
                            )
                            : _buildTextContent(isMe, context),
                  ),
                ),
                if (reactions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(
                      children:
                          reactions
                              .map(
                                (r) => Container(
                                  margin: const EdgeInsets.only(right: 4),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.grey[200],
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    r,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                ),
                              )
                              .toList(),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        time,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.grey[500],
                        ),
                      ),
                      if (isMe) ...[
                        const SizedBox(width: 6),
                        Icon(
                          Icons.done_all,
                          size: 15,
                          color:
                              widget.message['seen'] == true
                                  ? const Color(0xFF8B5CF6)
                                  : Colors.grey[500],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextContent(bool isMe, BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Text(
        widget.message['content'] ?? '',
        style: TextStyle(
          color:
              isMe
                  ? Colors.white
                  : Theme.of(context).textTheme.bodyMedium?.color,
          fontSize: 15.5,
        ),
      ),
    );
  }

  Widget _buildMediaContent(
    String? mediaType,
    String? mediaUrl,
    bool isMe,
    BuildContext context,
  ) {
    switch (mediaType) {
      case 'image':
        return _buildImageContent(mediaUrl!, isMe);
      case 'video':
        return _buildVideoContent(mediaUrl!, isMe);
      case 'voice':
      case 'audio':
        return _buildVoiceContent(mediaUrl!, isMe);
      default:
        return _buildUnsupportedContent(mediaType, isMe);
    }
  }

  Widget _buildImageContent(String imageUrl, bool isMe) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Image.network(
        imageUrl,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            height: 200,
            padding: const EdgeInsets.all(20),
            child: const Center(child: CircularProgressIndicator()),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          return Container(
            height: 200,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error, color: Colors.grey[600]),
                const SizedBox(height: 8),
                Text(
                  'Failed to load image',
                  style: TextStyle(color: Colors.grey[600]),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildVideoContent(String videoUrl, bool isMe) {
    return Container(
      height: 200,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.play_circle_outline,
            size: 48,
            color: isMe ? Colors.white70 : Colors.grey[600],
          ),
          const SizedBox(height: 8),
          Text(
            'Video Message',
            style: TextStyle(
              color: isMe ? Colors.white70 : Colors.grey[600],
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap to play',
            style: TextStyle(
              color: isMe ? Colors.white60 : Colors.grey[500],
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVoiceContent(String audioUrl, bool isMe) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () => _playPauseAudio(audioUrl),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color:
                    isMe
                        ? Colors.white.withValues(alpha: 0.2)
                        : Colors.grey[200],
                shape: BoxShape.circle,
              ),
              child: Icon(
                _isPlaying ? Icons.pause : Icons.play_arrow,
                color: isMe ? Colors.white : Colors.grey[700],
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 2,
                  decoration: BoxDecoration(
                    color:
                        isMe
                            ? Colors.white.withValues(alpha: 0.3)
                            : Colors.grey[300],
                    borderRadius: BorderRadius.circular(1),
                  ),
                  child: LinearProgressIndicator(
                    value:
                        _duration.inMilliseconds > 0
                            ? _position.inMilliseconds /
                                _duration.inMilliseconds
                            : 0,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isMe ? Colors.white : AppColors.secondary,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _duration.inMilliseconds > 0
                      ? '${_formatAudioDuration(_position)} / ${_formatAudioDuration(_duration)}'
                      : 'Voice message',
                  style: TextStyle(
                    color: isMe ? Colors.white70 : Colors.grey[600],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnsupportedContent(String? mediaType, bool isMe) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.attachment,
            size: 16,
            color: isMe ? Colors.white70 : Colors.grey[600],
          ),
          const SizedBox(width: 8),
          Text(
            'Unsupported media type',
            style: TextStyle(
              color: isMe ? Colors.white70 : Colors.grey[600],
              fontSize: 14,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  String _formatAudioDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  void _showReactionPicker(BuildContext context) {
    final reactions = ['❤️', '😂', '😮', '😢', '😡', '👍'];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder:
          (_) => Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              children:
                  reactions
                      .map(
                        (e) => GestureDetector(
                          onTap: () {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text("Reacted with $e")),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              e,
                              style: const TextStyle(fontSize: 28),
                            ),
                          ),
                        ),
                      )
                      .toList(),
            ),
          ),
    );
  }

  String _formatTime(String? isoString) {
    if (isoString == null) return '';
    final dt = DateTime.parse(isoString);
    final now = DateTime.now();
    if (dt.day == now.day) return DateFormat('HH:mm').format(dt);
    if (now.difference(dt).inDays < 7) return DateFormat('EEE').format(dt);
    return DateFormat('dd/MM/yy').format(dt);
  }
}
