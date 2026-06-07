import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import '../constants/app_colors.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final SupabaseClient _supabase = Supabase.instance.client;
  StreamSubscription<List<Map<String, dynamic>>>? _notificationSubscription;
  final StreamController<Map<String, dynamic>> _notificationController =
      StreamController<Map<String, dynamic>>.broadcast();

  final Set<String> _processedNotificationIds = <String>{};
  final AudioPlayer _audioPlayer = AudioPlayer();
  String? _currentUserId;
  DateTime? _serviceStartTime; // Track when service started listening

  Stream<Map<String, dynamic>> get notificationStream =>
      _notificationController.stream;

  Future<void> startListening(String userId) async {
    if (_currentUserId == userId && _notificationSubscription != null) {
      print('NotificationService: Already listening for user $userId');
      return;
    }

    print('NotificationService: Starting to listen for user $userId');
    _currentUserId = userId;
    _serviceStartTime = DateTime.now(); // Record when we started listening

    // Stop any existing subscription
    await stopListening();

    // Listen to real-time notifications
    _notificationSubscription = _supabase
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .listen(
          (data) {
            _handleNotifications(data);
          },
          onError: (error) {
            print('NotificationService: Stream error - $error');
            print('');
            print('⚠️  REAL-TIME NOT ENABLED ⚠️');
            print('To fix this error:');
            print('1. Go to Supabase Dashboard');
            print('2. Navigate to Database → Replication');
            print('3. Enable real-time for "notifications" table');
            print('4. Restart the app');
            print('');
            print('Or run this SQL:');
            print(
              'ALTER PUBLICATION supabase_realtime ADD TABLE notifications;',
            );
            print('');
          },
        );
  }

  void _handleNotifications(List<Map<String, dynamic>> notifications) {
    for (final notification in notifications) {
      final notificationId = notification['id'].toString();
      final popupShown = notification['popup_shown'] as bool? ?? false;
      final createdAt = DateTime.parse(notification['created_at'] as String);

      // Only show popup if:
      // 1. Notification was created AFTER we started listening (not old notifications)
      // 2. Popup hasn't been shown yet
      // 3. We haven't already processed this notification
      final isNewNotification = _serviceStartTime != null && 
                                 createdAt.isAfter(_serviceStartTime!);

      if (isNewNotification && 
          !popupShown && 
          !_processedNotificationIds.contains(notificationId)) {
        print(
          'NotificationService: New notification detected - $notificationId (created: $createdAt)',
        );
        _processedNotificationIds.add(notificationId);

        // Play notification sound
        _playNotificationSound();

        // Emit notification to stream
        _notificationController.add(notification);

        // Mark as shown in database
        _markPopupAsShown(notificationId);
      }
    }
  }

  Future<void> _playNotificationSound() async {
    try {
      // Try to play asset sound first
      await _audioPlayer.setAsset('assets/sounds/notification.mp3');
      await _audioPlayer.play();
    } catch (e) {
      print('NotificationService: Asset sound not found, using fallback - $e');
      // Fallback: Use online notification sound
      try {
        await _audioPlayer.setUrl(
          'https://actions.google.com/sounds/v1/alarms/beep_short.ogg',
        );
        await _audioPlayer.play();
      } catch (fallbackError) {
        print(
          'NotificationService: All sound playback failed - $fallbackError',
        );
        // Silent fail - notification will still show visually
      }
    }
  }

  Future<void> _markPopupAsShown(String notificationId) async {
    try {
      await _supabase
          .from('notifications')
          .update({'popup_shown': true})
          .eq('id', notificationId);
      print(
        'NotificationService: Marked notification $notificationId as shown',
      );
    } catch (e) {
      print('NotificationService: Error marking popup as shown - $e');
    }
  }

  Future<void> stopListening() async {
    await _notificationSubscription?.cancel();
    _notificationSubscription = null;
    _processedNotificationIds.clear();
    _serviceStartTime = null; // Clear the start time when stopping
  }

  Future<void> dispose() async {
    await stopListening();
    await _audioPlayer.dispose();
    await _notificationController.close();
  }

  static void showNotificationPopup(
    BuildContext context,
    Map<String, dynamic> notification,
  ) {
    if (!context.mounted) return;

    print(
      'NotificationService: Showing popup for notification ${notification['id']}',
    );

    final overlay = Overlay.of(context);
    late OverlayEntry overlayEntry;

    overlayEntry = OverlayEntry(
      builder:
          (context) => NotificationPopupWidget(
            notification: notification,
            onTap: () {
              overlayEntry.remove();
              context.go('/notifications');
            },
            onDismiss: () {
              overlayEntry.remove();
            },
          ),
    );

    overlay.insert(overlayEntry);

    // Auto-dismiss after 6 seconds
    Timer(const Duration(seconds: 6), () {
      if (overlayEntry.mounted) {
        overlayEntry.remove();
      }
    });
  }
}

class NotificationPopupWidget extends StatefulWidget {
  final Map<String, dynamic> notification;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  const NotificationPopupWidget({
    super.key,
    required this.notification,
    required this.onTap,
    required this.onDismiss,
  });

  @override
  State<NotificationPopupWidget> createState() =>
      _NotificationPopupWidgetState();
}

class _NotificationPopupWidgetState extends State<NotificationPopupWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.elasticOut));

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeIn));

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _dismiss() {
    _controller.reverse().then((_) {
      widget.onDismiss();
    });
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.notification['type'] as String? ?? 'default';
    final title = widget.notification['title'] as String? ?? 'New Notification';
    final message = widget.notification['message'] as String? ?? '';

    return Positioned(
      top: MediaQuery.of(context).padding.top + 12,
      left: 12,
      right: 12,
      child: SlideTransition(
        position: _slideAnimation,
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Material(
            color: Colors.transparent,
            child: GestureDetector(
              onTap: widget.onTap,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 400),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Colors.white, Colors.grey[50]!],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: _getNotificationColor(type).withOpacity(0.3),
                      blurRadius: 24,
                      spreadRadius: 0,
                      offset: const Offset(0, 8),
                    ),
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 16,
                      spreadRadius: -4,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  border: Border.all(
                    color: _getNotificationColor(type).withOpacity(0.2),
                    width: 1.5,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Stack(
                    children: [
                      // Accent bar on the left
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        child: Container(
                          width: 4,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                _getNotificationColor(type),
                                _getNotificationColor(type).withOpacity(0.6),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Main content
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                        child: Row(
                          children: [
                            // Icon with gradient background
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    _getNotificationColor(
                                      type,
                                    ).withOpacity(0.15),
                                    _getNotificationColor(
                                      type,
                                    ).withOpacity(0.05),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _getNotificationColor(
                                    type,
                                  ).withOpacity(0.3),
                                  width: 1,
                                ),
                              ),
                              child: Icon(
                                _getNotificationIcon(type),
                                color: _getNotificationColor(type),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),

                            // Content
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          title,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF1F2937),
                                            letterSpacing: -0.2,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _getNotificationColor(
                                            type,
                                          ).withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Text(
                                          'NEW',
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                            color: _getNotificationColor(type),
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    message,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey[600],
                                      height: 1.3,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(width: 8),

                            // Close button
                            GestureDetector(
                              onTap: _dismiss,
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: Colors.grey[100],
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  Icons.close,
                                  size: 16,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _getNotificationColor(String type) {
    switch (type) {
      case 'trade_request':
        return AppColors.secondary;
      case 'trade_accepted':
        return Colors.green;
      case 'trade_completed':
        return Colors.purple;
      case 'trade_rejected':
        return Colors.red;
      case 'message':
        return Colors.teal;
      case 'time_banking':
      case 'time_banking_request':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  IconData _getNotificationIcon(String type) {
    switch (type) {
      case 'trade_request':
        return Icons.swap_horiz;
      case 'trade_accepted':
        return Icons.check_circle;
      case 'trade_completed':
        return Icons.done_all;
      case 'trade_rejected':
        return Icons.cancel;
      case 'message':
        return Icons.message;
      case 'time_banking':
      case 'time_banking_request':
        return Icons.access_time;
      default:
        return Icons.notifications;
    }
  }
}

class NotificationProvider extends ChangeNotifier {
  final NotificationService _service = NotificationService();
  StreamSubscription<Map<String, dynamic>>? _subscription;
  BuildContext? _context;
  String? _currentUserId;

  Future<void> initialize(BuildContext context, String userId) async {
    if (_currentUserId == userId && _subscription != null) {
      print('NotificationProvider: Already initialized for user $userId');
      _context = context;
      return;
    }

    print('NotificationProvider: Initializing for user $userId');

    // Clean up previous subscription
    await _subscription?.cancel();

    _context = context;
    _currentUserId = userId;

    // Start listening to notifications
    await _service.startListening(userId);

    // Subscribe to notification stream
    _subscription = _service.notificationStream.listen((notification) {
      print(
        'NotificationProvider: Received notification ${notification['id']}',
      );
      if (_context != null && _context!.mounted) {
        NotificationService.showNotificationPopup(_context!, notification);
      }
    });
  }

  void updateContext(BuildContext context) {
    _context = context;
  }

  @override
  Future<void> dispose() async {
    print('NotificationProvider: Disposing');
    await _subscription?.cancel();
    await _service.dispose();
    super.dispose();
  }
}
