import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/database_service.dart';
import 'offer_help_screen.dart';
import 'time_request_details_screen.dart';

class TimeBankingScreen extends StatefulWidget {
  const TimeBankingScreen({super.key});

  @override
  State<TimeBankingScreen> createState() => _TimeBankingScreenState();
}

class _TimeBankingScreenState extends State<TimeBankingScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late ScrollController _scrollController;
  int _timeBalance = 0;
  int _earnedHours = 0;
  int _spentHours = 0;
  List<Map<String, dynamic>> _requests = [];
  List<Map<String, dynamic>> _myRequests = [];
  List<Map<String, dynamic>> _acceptedRequests = [];
  List<Map<String, dynamic>> _completedRequests = [];
  bool _isLoading = true;
  bool _isCardCollapsed = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _scrollController = ScrollController();
    _scrollController.addListener(_onScroll);
    _loadData();
  }

  void _onScroll() {
    // Collapse when scrolling down (offset > 50), expand when at top
    if (_scrollController.hasClients) {
      final shouldCollapse = _scrollController.offset > 50;
      if (shouldCollapse != _isCardCollapsed) {
        setState(() {
          _isCardCollapsed = shouldCollapse;
        });
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = DatabaseService();

    if (authProvider.user == null) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please log in to view time banking data'),
          ),
        );
      }
      return;
    }

    try {
      setState(() => _isLoading = true);

      final results = await Future.wait([
        databaseService
            .getTimeBankingRequests(), // Available requests (open status, no provider)
        databaseService.getTimeBankingRequests(
          userId: authProvider.user!.id,
          isRequester: true,
        ), // My requests
        databaseService.getTimeBankingRequests(
          userId: authProvider.user!.id,
          isProvider: true,
        ), // Accepted requests (as provider)
        databaseService.getTimeBankingRequests(
          userId: authProvider.user!.id,
          isRequester: true,
          statusFilter: 'completed',
        ), // Completed requests
        databaseService.getTimeBankingTransactions(authProvider.user!.id),
      ]).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception(
            'Request timed out. Please check your internet connection.',
          );
        },
      );

      final requestsResult = results[0];
      final myRequestsResult = results[1];
      final acceptedRequestsResult = results[2];
      final completedRequestsResult = results[3];
      final transactionsResult = results[4];

      // Calculate balance and stats from transactions
      int earned = 0;
      int spent = 0;
      for (var transaction in transactionsResult) {
        final hours = (transaction['hours'] as num?)?.toInt() ?? 0;
        if (transaction['transaction_type'] == 'earned') {
          earned += hours;
        } else {
          spent += hours;
        }
      }

      // Filter out user's own requests from available requests
      final filteredRequests =
          requestsResult
              .where(
                (request) => request['requester_id'] != authProvider.user!.id,
              )
              .toList();

      // Filter my requests to exclude completed ones so creators can track open/accepted/etc.
      final activeMyRequests =
          myRequestsResult
              .where((request) => request['status'] != 'completed')
              .toList();

      if (mounted) {
        setState(() {
          _requests = List<Map<String, dynamic>>.from(filteredRequests);
          _myRequests = List<Map<String, dynamic>>.from(activeMyRequests);
          _acceptedRequests = List<Map<String, dynamic>>.from(
            acceptedRequestsResult.where((r) => r['status'] == 'accepted'),
          );
          _completedRequests = List<Map<String, dynamic>>.from(
            completedRequestsResult,
          );
          _timeBalance = earned - spent;
          _earnedHours = earned;
          _spentHours = spent;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading time banking data: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load data: ${e.toString()}'),
            action: SnackBarAction(label: 'Retry', onPressed: _loadData),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Stack(
      children: [
        Column(
          children: [
            // Time Balance Card with Collapse Animation
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              margin: const EdgeInsets.all(16),
              padding: EdgeInsets.all(_isCardCollapsed ? 12 : 20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.secondary, AppColors.secondaryDark],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  // Always visible: Title and Balance
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        _timeBalance.toString(),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: _isCardCollapsed ? 24 : 36,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'hours',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: _isCardCollapsed ? 14 : 16,
                        ),
                      ),
                    ],
                  ),

                  // Collapsible content
                  AnimatedCrossFade(
                    duration: const Duration(milliseconds: 300),
                    crossFadeState:
                        _isCardCollapsed
                            ? CrossFadeState.showSecond
                            : CrossFadeState.showFirst,
                    firstChild: Column(
                      children: [
                        const SizedBox(height: 8),
                        const Text(
                          'Available Time Credits',
                          style: TextStyle(color: Colors.white, fontSize: 14),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '1 hour = 1 hour of community help',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  children: [
                                    const Text(
                                      'Earned',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _earnedHours.toString(),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  children: [
                                    const Text(
                                      'Spent',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _spentHours.toString(),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    secondChild: const SizedBox.shrink(),
                  ),
                ],
              ),
            ),

            // Tabs
            TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: 'Available'),
                Tab(text: 'My Requests'),
                Tab(text: 'Accepted'),
                Tab(text: 'History'),
              ],
              labelColor: AppColors.secondary,
              unselectedLabelColor: Colors.grey,
              indicatorColor: AppColors.secondary,
            ),

            // Tab Content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _AvailableRequestsTab(
                    requests: _requests,
                    refreshCallback: _loadData,
                    scrollController: _scrollController,
                  ),
                  _MyRequestsTab(
                    requests: _myRequests,
                    refreshCallback: _loadData,
                    scrollController: _scrollController,
                  ),
                  _AcceptedRequestsTab(
                    requests: _acceptedRequests,
                    refreshCallback: _loadData,
                    scrollController: _scrollController,
                  ),
                  _HistoryTab(
                    requests: _completedRequests,
                    scrollController: _scrollController,
                  ),
                ],
              ),
            ),
          ],
        ),
        // Create Request FAB
        Positioned(
          top: 24,
          right: 24,
          child: FloatingActionButton(
            onPressed: _showCreateRequestDialog,
            backgroundColor: AppColors.secondaryDark,
            child: const Icon(Icons.add, color: Colors.white),
          ),
        ),
      ],
    );
  }

  void _showCreateRequestDialog() {
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder:
          (context) => CreateTimeRequestSheet(
            onRequestCreated: () {
              _loadData(); // Refresh data after creating a request
            },
          ),
    ).then((result) {
      // Show success message if request was created successfully
      if (result == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Time request created successfully!')),
        );
      }
    });
  }
}

class _AvailableRequestsTab extends StatelessWidget {
  final List<Map<String, dynamic>> requests;
  final VoidCallback refreshCallback;
  final ScrollController scrollController;

  const _AvailableRequestsTab({
    required this.requests,
    required this.refreshCallback,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    if (requests.isEmpty) {
      return RefreshIndicator(
        onRefresh: () async {
          refreshCallback();
          await Future.delayed(const Duration(milliseconds: 500));
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.6,
            child: const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.access_time, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    'No available requests',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Pull down to refresh',
                    style: TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        refreshCallback();
        await Future.delayed(const Duration(milliseconds: 500));
      },
      child: ListView.builder(
        controller: scrollController,
        padding: const EdgeInsets.all(16),
        itemCount: requests.length,
        itemBuilder: (context, index) {
          final request = requests[index];
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey[200]!),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            request['title'] ?? 'Time Request',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: Colors.black,
                            ),
                          ),

                          const SizedBox(height: 4),

                          Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.person,
                                    size: 14,
                                    color: Colors.grey,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    request['requester']?['display_name'] ??
                                        request['requester_name'] ??
                                        'Unknown User',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.location_on,
                                    size: 14,
                                    color: Colors.grey,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      request['location'] ?? 'Unknown location',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.secondary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${request['hours_requested'] ?? 0}h',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.secondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                Text(
                  request['description'] ?? 'No description',
                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),

                const SizedBox(height: 12),

                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        request['category'] ?? 'General',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black,
                        ),
                      ),
                    ),

                    const Spacer(),

                    ElevatedButton(
                      onPressed: () async {
                        final result = await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder:
                                (context) => OfferHelpScreen(request: request),
                          ),
                        );
                        if (result == true) {
                          refreshCallback(); // Refresh data if help was offered
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.secondary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                      ),
                      child: const Text('Offer Help'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MyRequestsTab extends StatelessWidget {
  final List<Map<String, dynamic>> requests;
  final VoidCallback refreshCallback;
  final ScrollController scrollController;

  const _MyRequestsTab({
    required this.requests,
    required this.refreshCallback,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    if (requests.isEmpty) {
      return const Center(
        child: Text('No requests yet', style: TextStyle(color: Colors.grey)),
      );
    }

    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: requests.length,
      itemBuilder: (context, index) {
        final request = requests[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey[200]!),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      request['title'] ?? 'My Request',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: Colors.black,
                      ),
                    ),
                  ),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _getStatusColor(request['status']),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      request['status'] ?? 'open',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              if (request['provider_name'] != null)
                Text(
                  'Provider: ${request['provider_name']}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),

              const SizedBox(height: 4),

              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${request['hours_requested'] ?? 0}h',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.secondary,
                      ),
                    ),
                  ),

                  const Spacer(),

                  if (request['status'] == 'accepted')
                    ElevatedButton(
                      onPressed: () async {
                        final result = await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder:
                                (context) =>
                                    TimeRequestDetailsScreen(request: request),
                          ),
                        );
                        if (result == true) {
                          refreshCallback(); // Refresh data if request was completed
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Complete'),
                    )
                  else
                    OutlinedButton(
                      onPressed: () async {
                        final result = await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder:
                                (context) =>
                                    TimeRequestDetailsScreen(request: request),
                          ),
                        );
                        if (result == true) {
                          refreshCallback(); // Refresh data if request was updated
                        }
                      },
                      child: const Text('View'),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Color _getStatusColor(String? status) {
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

class _AcceptedRequestsTab extends StatelessWidget {
  final List<Map<String, dynamic>> requests;
  final VoidCallback refreshCallback;
  final ScrollController scrollController;

  const _AcceptedRequestsTab({
    required this.requests,
    required this.refreshCallback,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    if (requests.isEmpty) {
      return const Center(
        child: Text(
          'No accepted requests',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: requests.length,
      itemBuilder: (context, index) {
        final request = requests[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey[200]!),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      request['title'] ?? 'Accepted Request',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: Colors.black,
                      ),
                    ),
                  ),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'accepted',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              Text(
                'Requester: ${request['requester']?['display_name'] ?? request['requester_name'] ?? 'Unknown User'}',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),

              const SizedBox(height: 4),

              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${request['hours_requested'] ?? 0}h',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.secondary,
                      ),
                    ),
                  ),

                  const Spacer(),

                  ElevatedButton(
                    onPressed: () async {
                      final result = await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder:
                              (context) =>
                                  TimeRequestDetailsScreen(request: request),
                        ),
                      );
                      if (result == true) {
                        refreshCallback(); // Refresh data if request was completed
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Complete'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HistoryTab extends StatelessWidget {
  final List<Map<String, dynamic>> requests;
  final ScrollController scrollController;

  const _HistoryTab({required this.requests, required this.scrollController});

  @override
  Widget build(BuildContext context) {
    if (requests.isEmpty) {
      return const Center(
        child: Text(
          'No completed requests',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: requests.length,
      itemBuilder: (context, index) {
        final request = requests[index];

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey[200]!),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.secondary.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.check_circle,
                  color: AppColors.secondary,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request['title'] ?? 'Completed Request',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.black,
                      ),
                    ),

                    Text(
                      'Completed • ${_formatDate(request['completed_at'] ?? request['updated_at'])}',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),

              Text(
                '${request['hours_requested'] ?? 0}h',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.secondary,
                ),
              ),
            ],
          ),
        );
      },
    );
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
      } else {
        return 'Just now';
      }
    } catch (e) {
      return 'Unknown date';
    }
  }
}

class CreateTimeRequestSheet extends StatefulWidget {
  final VoidCallback? onRequestCreated;

  const CreateTimeRequestSheet({super.key, this.onRequestCreated});

  @override
  State<CreateTimeRequestSheet> createState() => _CreateTimeRequestSheetState();
}

class _CreateTimeRequestSheetState extends State<CreateTimeRequestSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _hoursController = TextEditingController();
  final _locationController = TextEditingController();
  String _selectedCategory = 'General';
  bool _isSubmitting = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _hoursController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _createRequest() async {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.user == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You must be logged in to create a request'),
          ),
        );
      }
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // Use the provider instance instead of creating a new one
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );

      // Validate hours input
      double hoursRequested;
      try {
        hoursRequested = double.parse(_hoursController.text);
        if (hoursRequested <= 0) {
          throw FormatException('Hours must be greater than 0');
        }
      } catch (e) {
        if (mounted) {
          setState(() => _isSubmitting = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please enter a valid number of hours'),
            ),
          );
        }
        return;
      }

      // Get requester name from profile
      final userProfile = await databaseService.getProfile(
        authProvider.user!.id,
      );
      final requesterName =
          userProfile?['display_name'] ??
          authProvider.user!.email ??
          'Unknown User';

      // Create the request data - only include fields that exist in the base schema
      final requestData = {
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'hours_requested': hoursRequested,
        'category': _selectedCategory,
        'location': _locationController.text.trim(),
        'requester_id': authProvider.user!.id,
        'status': 'open',
      };

      // Try to include requester_name if the column exists (from migration)
      try {
        requestData['requester_name'] = requesterName;
        await databaseService.createTimeBankingRequest(requestData);
      } catch (e) {
        // If it fails due to missing column, retry without requester_name
        if (e.toString().contains(
          'column "requester_name" of relation "time_banking_requests" does not exist',
        )) {
          requestData.remove('requester_name');
          await databaseService.createTimeBankingRequest(requestData);
        } else {
          rethrow;
        }
      }

      // Success - close modal and let parent handle the success message
      if (mounted) {
        widget.onRequestCreated?.call();
        Navigator.of(context).pop(true); // Return true to indicate success
      }
    } catch (e) {
      print(
        'Error creating time banking request: $e',
      ); // Keep this for debugging actual errors
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error creating request: ${e.toString()}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      height: MediaQuery.of(context).size.height * 0.9,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Request Time Credit Help',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),

                const Spacer(),

                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),

            const SizedBox(height: 20),

            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        labelText: 'Task Description',
                        hintText: 'What do you need help with?',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      validator: (value) {
                        if (value?.isEmpty ?? true) {
                          return 'Please enter a task description';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _descriptionController,
                      decoration: InputDecoration(
                        labelText: 'Detailed Description',
                        hintText: 'Provide more details...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      maxLines: 3,
                      validator: (value) {
                        if (value?.isEmpty ?? true) {
                          return 'Please enter a detailed description';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth < 400) {
                          // Stack vertically on small screens
                          return Column(
                            children: [
                              TextFormField(
                                controller: _hoursController,
                                decoration: InputDecoration(
                                  labelText: 'Estimated Hours',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                validator: (value) {
                                  if (value?.isEmpty ?? true) {
                                    return 'Please enter hours';
                                  }
                                  final hours = double.tryParse(value!);
                                  if (hours == null) {
                                    return 'Please enter a valid number';
                                  }
                                  if (hours <= 0) {
                                    return 'Hours must be greater than 0';
                                  }
                                  if (hours > 999) {
                                    return 'Hours cannot exceed 999';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 16),
                              DropdownButtonFormField<String>(
                                value: _selectedCategory,
                                decoration: InputDecoration(
                                  labelText: 'Category',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'General',
                                    child: Text('General'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Physical',
                                    child: Text('Physical'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Professional',
                                    child: Text('Professional'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Education',
                                    child: Text('Education'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Pet Care',
                                    child: Text('Pet Care'),
                                  ),
                                ],
                                onChanged: (value) {
                                  setState(() => _selectedCategory = value!);
                                },
                              ),
                            ],
                          );
                        }
                        // Row layout for larger screens
                        return Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _hoursController,
                                decoration: InputDecoration(
                                  labelText: 'Estimated Hours',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                validator: (value) {
                                  if (value?.isEmpty ?? true) {
                                    return 'Please enter hours';
                                  }
                                  final hours = double.tryParse(value!);
                                  if (hours == null) {
                                    return 'Please enter a valid number';
                                  }
                                  if (hours <= 0) {
                                    return 'Hours must be greater than 0';
                                  }
                                  if (hours > 999) {
                                    return 'Hours cannot exceed 999';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: _selectedCategory,
                                decoration: InputDecoration(
                                  labelText: 'Category',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'General',
                                    child: Text('General'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Physical',
                                    child: Text('Physical'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Professional',
                                    child: Text('Professional'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Education',
                                    child: Text('Education'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Pet Care',
                                    child: Text('Pet Care'),
                                  ),
                                ],
                                onChanged: (value) {
                                  setState(() => _selectedCategory = value!);
                                },
                              ),
                            ),
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _locationController,
                      decoration: InputDecoration(
                        labelText: 'Location',
                        hintText: 'Where should this take place?',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      validator: (value) {
                        if (value?.isEmpty ?? true) {
                          return 'Please enter a location';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            SafeArea(
              child: Row(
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
                      onPressed: _isSubmitting ? null : _createRequest,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.secondary,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child:
                          _isSubmitting
                              ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                              : const Text(
                                'Post Request',
                                style: TextStyle(color: Colors.white),
                              ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
