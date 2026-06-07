import 'dart:ui';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import '../services/database_service.dart';
import '../widgets/main_layout.dart';
import 'time_request_details_screen.dart';
import 'package:heroicons/heroicons.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> with WidgetsBindingObserver {
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadNotifications();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Refresh notifications when app comes back to foreground
    if (state == AppLifecycleState.resumed) {
      _loadNotifications();
    }
  }

  // Method to immediately update notification read status
  void _markNotificationAsReadLocally(String notificationId) {
    setState(() {
      final notificationIndex = _notifications.indexWhere((n) => n['id'] == notificationId);
      if (notificationIndex != -1) {
        _notifications[notificationIndex]['isRead'] = true;
      }
    });
    
    // Immediately decrement the badge count in MainLayout for instant feedback
    _decrementMainLayoutBadge();
  }

  // Method to mark notification as read in database
  Future<void> _markNotificationAsRead(String notificationId) async {
    final databaseService = Provider.of<DatabaseService>(context, listen: false);
    try {
      await databaseService.markNotificationAsRead(notificationId);
    } catch (e) {
      print('Error marking notification as read: $e');
    }
  }

  // Helper to decrement badge count in MainLayout
  void _decrementMainLayoutBadge() {
    try {
      final mainLayoutContext = context.findAncestorStateOfType<MainLayoutState>();
      mainLayoutContext?.decrementNotificationCount();
    } catch (e) {
      print('Could not update MainLayout badge: $e');
    }
  }

  // Helper to clear all badges in MainLayout
  void _clearMainLayoutBadge() {
    try {
      final mainLayoutContext = context.findAncestorStateOfType<MainLayoutState>();
      mainLayoutContext?.clearNotificationCount();
    } catch (e) {
      print('Could not clear MainLayout badge: $e');
    }
  }

  Future<void> _loadNotifications() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(context, listen: false);

    if (authProvider.user != null) {
      try {
        final notifications = await databaseService.getNotifications(authProvider.user!.id);
        setState(() {
          _notifications = notifications.map((notification) {
            final metadata = notification['metadata'] as Map<String, dynamic>? ?? {};
            final type = notification['type'] as String;

            return {
              'id': notification['id'].toString(),
              'type': type,
              'title': notification['title'],
              'message': notification['message'],
              'timestamp': DateTime.parse(notification['created_at']),
              'isRead': notification['is_read'] ?? false,
              'referenceId': notification['reference_id'],
              'metadata': metadata,
              'sender': {
                'name': metadata['sender_name'] ?? 'Unknown User',
                'avatar': null
              },
              'actionRequired': _requiresAction(type),
            };
          }).toList();
        });
      } catch (e) {
        print('Error loading notifications: $e');
        // Show error state
        setState(() {
          _notifications = [];
        });
      }
    }

    setState(() => _isLoading = false);
  }

  bool _requiresAction(String type) {
    return type == 'trade_request' || type == 'time_banking_request' || type == 'time_banking';
  }

  bool _isTradeNotification(String? type) {
    return type != null && [
      'trade_request',
      'trade_accepted',
      'trade_rejected',
      'trade_completed',
      'completion_code_set',
    ].contains(type);
  }


  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.secondary.withOpacity(0.05),
              Colors.white,
            ],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.secondary.withOpacity(0.2),
                      blurRadius: 20,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: const CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.secondary),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Loading notifications...',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final unreadCount = _notifications.where((n) => !n['isRead']).length;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.secondary.withOpacity(0.03),
            Colors.white,
            AppColors.secondary.withOpacity(0.02),
          ],
        ),
      ),
      child: Column(
        children: [
          // Mark all read button bar (only show if there are unread notifications)
          if (unreadCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.secondary.withOpacity(0.08),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: AppColors.secondary,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.secondary.withOpacity(0.4),
                          blurRadius: 6,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '$unreadCount unread',
                    style: TextStyle(
                      color: Colors.grey[700],
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Spacer(),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () async {
                        final authProvider = Provider.of<AuthProvider>(context, listen: false);
                        final databaseService = Provider.of<DatabaseService>(context, listen: false);

                        if (authProvider.user != null) {
                          try {
                            _clearMainLayoutBadge();
                            setState(() {
                              for (var notification in _notifications) {
                                notification['isRead'] = true;
                              }
                            });
                            await databaseService.markAllNotificationsAsRead(authProvider.user!.id);
                          } catch (e) {
                            print('Error marking notifications as read: $e');
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Failed to mark notifications as read')),
                            );
                          }
                        }
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.secondary.withOpacity(0.1),
                              AppColors.secondary.withOpacity(0.05),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppColors.secondary.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            HeroIcon(
                              HeroIcons.checkCircle,
                              style: HeroIconStyle.solid,
                              color: AppColors.secondary,
                              size: 14,
                            ),
                            SizedBox(width: 5),
                            Text(
                              'Mark all read',
                              style: TextStyle(
                                color: AppColors.secondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Notifications List
          Expanded(
            child: _notifications.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.secondary.withOpacity(0.1),
                                blurRadius: 20,
                                spreadRadius: 5,
                              ),
                            ],
                          ),
                          child: HeroIcon(
                            HeroIcons.bellSlash,
                            style: HeroIconStyle.outline,
                            color: AppColors.secondary.withOpacity(0.3),
                            size: 48,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No notifications yet',
                          style: TextStyle(
                            color: Colors.grey[700],
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'We\'ll notify you when something happens',
                          style: TextStyle(
                            color: Colors.grey[500],
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      await _loadNotifications();
                    },
                    color: AppColors.secondary,
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _notifications.length,
                      itemBuilder: (context, index) {
                        final notification = _notifications[index];
                        return _ModernNotificationItem(
                          notification: notification,
                          onTap: () async {
                            if (!notification['isRead']) {
                              _markNotificationAsReadLocally(notification['id']);
                              _markNotificationAsRead(notification['id']);
                            }

                            if (_isTradeNotification(notification['type']) && 
                                notification['metadata']?['trade_id'] != null) {
                              final tradeId = notification['metadata']['trade_id'].toString();
                              await context.push('/trade-details/$tradeId');
                            }
                            else if ((notification['type'] == 'time_banking' || notification['type'] == 'time_banking_request') &&
                                (notification['metadata']?['request_id'] != null || notification['referenceId'] != null)) {
                              final requestId = (notification['metadata']?['request_id'] ?? notification['referenceId']).toString();
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => TimeRequestDetailsLoaderScreen(requestId: requestId),
                                ),
                              );
                            } else {
                              await context.push('/notification-details/${notification['id']}');
                            }
                            
                            _loadNotifications();
                          },
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ModernNotificationItem extends StatelessWidget {
  final Map<String, dynamic> notification;
  final VoidCallback onTap;

  const _ModernNotificationItem({
    required this.notification,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isRead = notification['isRead'] as bool;
    final type = notification['type'] as String;
    final actionRequired = notification['actionRequired'] == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isRead
                    ? [Colors.white, Colors.white]
                    : [
                        AppColors.secondary.withOpacity(0.06),
                        AppColors.secondary.withOpacity(0.02),
                      ],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isRead
                    ? Colors.grey[200]!
                    : AppColors.secondary.withOpacity(0.2),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: isRead
                      ? Colors.grey.withOpacity(0.03)
                      : AppColors.secondary.withOpacity(0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Compact Icon
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                AppColors.secondary,
                                AppColors.secondaryDark,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.secondary.withOpacity(0.2),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Center(
                            child: HeroIcon(
                              _getNotificationIcon(type),
                              style: HeroIconStyle.solid,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Content
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Title with badge
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      notification['title'],
                                      style: TextStyle(
                                        fontWeight: isRead ? FontWeight.w600 : FontWeight.bold,
                                        color: Colors.black87,
                                        fontSize: 14,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ),
                                  if (!isRead)
                                    Container(
                                      margin: const EdgeInsets.only(left: 6),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            AppColors.secondary,
                                            AppColors.secondaryDark,
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppColors.secondary.withOpacity(0.2),
                                            blurRadius: 4,
                                            offset: const Offset(0, 1),
                                          ),
                                        ],
                                      ),
                                      child: const Text(
                                        'NEW',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              
                              // Message
                              Text(
                                notification['message'],
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontSize: 12,
                                  height: 1.3,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 8),
                              
                              // Footer with time and action badge
                              Row(
                                children: [
                                  // Time with icon
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.grey[100],
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        HeroIcon(
                                          HeroIcons.clock,
                                          style: HeroIconStyle.solid,
                                          color: Colors.grey[500],
                                          size: 10,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          _getTimeAgo(notification['timestamp']),
                                          style: TextStyle(
                                            color: Colors.grey[600],
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  
                                  const Spacer(),
                                  
                                  // Action required badge
                                  if (actionRequired)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            AppColors.secondary,
                                            AppColors.secondaryDark,
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppColors.secondary.withOpacity(0.2),
                                            blurRadius: 4,
                                            offset: const Offset(0, 1),
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: const [
                                          HeroIcon(
                                            HeroIcons.exclamationCircle,
                                            style: HeroIconStyle.solid,
                                            color: Colors.white,
                                            size: 10,
                                          ),
                                          SizedBox(width: 4),
                                          Text(
                                            'Action needed',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.2,
                                            ),
                                          ),
                                        ],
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
                  
                  // Unread indicator line
                  if (!isRead)
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      child: Container(
                        width: 3,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              AppColors.secondary,
                              AppColors.secondaryDark,
                            ],
                          ),
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(12),
                            bottomLeft: Radius.circular(12),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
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

  HeroIcons _getNotificationIcon(String type) {
    switch (type) {
      case 'trade_request':
      case 'trade_accepted':
      case 'trade_rejected':
      case 'trade_completed':
        return HeroIcons.arrowsRightLeft;
      case 'message':
        return HeroIcons.chatBubbleLeftRight;
      case 'time_banking':
      case 'time_banking_request':
        return HeroIcons.clock;
      case 'rating_received':
        return HeroIcons.star;
      case 'business_verified':
        return HeroIcons.checkBadge;
      default:
        return HeroIcons.bell;
    }
  }

  Color _getNotificationColor(String type) {
    // All notifications use brand green colors
    return AppColors.secondary;
  }
}