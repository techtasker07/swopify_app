import 'dart:io';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/nigerian_locations.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:heroicons/heroicons.dart';
import '../providers/auth_provider.dart';
import '../services/database_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Map<String, dynamic>? _userProfile;
  List<Map<String, dynamic>> _userRatings = [];
  bool _isLoading = true;

  final List<Map<String, dynamic>> _achievements = [
    {
      'id': 1,
      'name': 'First Trade',
      'description': 'Complete your first trade',
      'earned': true,
    },
    {
      'id': 2,
      'name': 'Trusted Trader',
      'description': '10 successful trades',
      'earned': true,
    },
    {
      'id': 3,
      'name': 'Community Helper',
      'description': '50 time bank hours',
      'earned': true,
    },
    {
      'id': 4,
      'name': 'Top Rated',
      'description': 'Maintain 4.5+ rating',
      'earned': true,
    },
    {
      'id': 5,
      'name': 'Master Barterer',
      'description': '100 successful trades',
      'earned': false,
    },
    {
      'id': 6,
      'name': 'Coin Collector',
      'description': 'Earn 1000 trade coins',
      'earned': false,
    },
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadProfileData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadProfileData() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final databaseService = Provider.of<DatabaseService>(
      context,
      listen: false,
    );

    if (authProvider.user != null) {
      try {
        final [profileResult, ratingsResult] = await Future.wait([
          databaseService.getProfile(authProvider.user!.id),
          databaseService.getUserRatings(authProvider.user!.id),
        ]);

        setState(() {
          _userProfile = profileResult as Map<String, dynamic>?;
          _userRatings =
              ratingsResult != null
                  ? List<Map<String, dynamic>>.from(ratingsResult as List)
                  : [];
          _isLoading = false;
        });
      } catch (e) {
        print('Error loading profile data: $e');
        setState(() => _isLoading = false);
      }
    }
  }

  void _showEditProfileDialog() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = _userProfile;

    final displayNameController = TextEditingController(
      text: user?['display_name'] ?? '',
    );
    final usernameController = TextEditingController(
      text: user?['username'] ?? '',
    );
    final bioController = TextEditingController(text: user?['bio'] ?? '');

    // Derive a simple editable string for location, regardless of whether it's stored
    // as plain text or JSON in the database.
    final rawLocation = user?['location'];
    final locationText =
        rawLocation is String
            ? rawLocation
            : rawLocation is Map
            ? (rawLocation['state']?.toString() ??
                rawLocation['name']?.toString() ??
                '')
            : '';
    final locationController = TextEditingController(text: locationText);

    showDialog(
      context: context,
      builder:
          (context) => _EditProfileDialog(
            displayNameController: displayNameController,
            usernameController: usernameController,
            bioController: bioController,
            locationController: locationController,
            currentAvatarUrl: user?['avatar_url'],
            userId: authProvider.user!.id,
            initialState: user?['state'] as String?,
            initialLga: user?['lga'] as String?,
            onProfileUpdated: _loadProfileData,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final user = _userProfile;
    final displayName =
        user?['display_name'] ?? user?['email']?.split('@')[0] ?? 'User';
    final username = user?['username'] ?? '';
    final bio =
        user?['bio'] ??
        'Passionate about sustainable living and community sharing. Love trading electronics and books!';
    final rating = user?['average_rating'] ?? 0.0;
    final totalTrades = user?['successful_trades'] ?? 0;
    final barterScore = user?['barter_score'] ?? 0;

    // Handle location possibly being stored as JSON (e.g. {"state": "..."}) instead of a plain string
    final rawLocation = user?['location'];
    final locationText =
        rawLocation is String
            ? rawLocation
            : rawLocation is Map
            ? (rawLocation['state']?.toString() ??
                rawLocation['name']?.toString() ??
                'Location not set')
            : 'Location not set';

    // Prefer state/lga columns for display
    final stateVal = user?['state'] as String?;
    final lgaVal = user?['lga'] as String?;
    final displayLocation =
        stateVal != null && stateVal.isNotEmpty
            ? (lgaVal != null && lgaVal.isNotEmpty
                ? '$lgaVal, $stateVal'
                : stateVal)
            : (locationText.isNotEmpty ? locationText : 'Location not set');

    final stats = [
      {
        'label': 'Score',
        'value': barterScore.toString(),
        'icon': HeroIcons.arrowTrendingUp,
        'style': HeroIconStyle.outline,
        'color': AppColors.secondary,
      },
      {
        'label': 'Rating',
        'value': rating.toStringAsFixed(1),
        'icon': HeroIcons.star,
        'style': HeroIconStyle.solid,
        'color': AppColors.secondary,
      },
      {
        'label': 'Badges',
        'value':
            '${_achievements.where((a) => a['earned']).length}/${_achievements.length}',
        'icon': HeroIcons.trophy,
        'style': HeroIconStyle.solid,
        'color': AppColors.secondary,
      },
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Profile Header
          Container(
            padding: const EdgeInsets.all(20),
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
              children: [
                // Avatar and basic info
                Row(
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: AppColors.secondary,
                      backgroundImage:
                          (user?['avatar_url'] != null &&
                                  user!['avatar_url'].toString().isNotEmpty)
                              ? NetworkImage(user['avatar_url'])
                              : null,
                      child:
                          (user?['avatar_url'] == null ||
                                  user!['avatar_url'].toString().isEmpty)
                              ? Text(
                                displayName[0].toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              )
                              : null,
                    ),

                    const SizedBox(width: 16),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),

                          if (username.isNotEmpty)
                            Text(
                              '@$username',
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.grey,
                              ),
                            ),

                          const SizedBox(height: 8),

                          Row(
                            children: [
                              const HeroIcon(
                                HeroIcons.mapPin,
                                style: HeroIconStyle.outline,
                                size: 16,
                                color: Colors.grey,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                displayLocation,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Bio
                Text(
                  bio,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.grey,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 16),

                // Edit Profile Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _showEditProfileDialog(),
                    icon: const HeroIcon(
                      HeroIcons.pencil,
                      style: HeroIconStyle.outline,
                      color: Colors.white,
                    ),
                    label: const Text('Edit Profile'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const HeroIcon(
                      HeroIcons.star,
                      style: HeroIconStyle.solid,
                      size: 16,
                      color: Colors.yellow,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      rating.toStringAsFixed(1),
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.black,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      ' ($totalTrades trades)',
                      style: const TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Interests
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: const [
                    _InterestChip(label: 'Electronics'),
                    _InterestChip(label: 'Books'),
                    _InterestChip(label: 'Sports'),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Stats Cards
          Container(
            padding: const EdgeInsets.all(2),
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
            child: GridView.count(
              crossAxisCount: 3,
              crossAxisSpacing: 2,
              mainAxisSpacing: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.5,
              children: stats.map((stat) => _StatCard(stat: stat)).toList(),
            ),
          ),

          const SizedBox(height: 24),

          // Tabs
          Container(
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
              children: [
                TabBar(
                  controller: _tabController,
                  tabs: const [
                    Tab(text: 'Achievements'),
                    Tab(text: 'Reviews'),
                    Tab(text: 'Stats'),
                  ],
                  labelColor: AppColors.secondary,
                  unselectedLabelColor: Colors.grey,
                  indicatorColor: AppColors.secondary,
                ),

                SizedBox(
                  height: 400,
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _AchievementsTab(achievements: _achievements),
                      _ReviewsTab(reviews: _userRatings),
                      _StatsTab(user: user),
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
}

class _EditProfileDialog extends StatefulWidget {
  final TextEditingController displayNameController;
  final TextEditingController usernameController;
  final TextEditingController bioController;
  final TextEditingController locationController;
  final String? currentAvatarUrl;
  final String userId;
  final String? initialState;
  final String? initialLga;
  final VoidCallback onProfileUpdated;

  const _EditProfileDialog({
    required this.displayNameController,
    required this.usernameController,
    required this.bioController,
    required this.locationController,
    required this.currentAvatarUrl,
    required this.userId,
    this.initialState,
    this.initialLga,
    required this.onProfileUpdated,
  });

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final ImagePicker _imagePicker = ImagePicker();
  XFile? _selectedImage;
  bool _isUploading = false;

  String? _selectedState;
  String? _selectedLga;
  List<String> _states = [];
  List<String> _lgas = [];
  bool _loadingStates = true;
  bool _loadingLgas = false;

  @override
  void initState() {
    super.initState();
    _selectedState = widget.initialState;
    _selectedLga = widget.initialLga;
    _loadStates();
  }

  Future<void> _loadStates() async {
    final db = Provider.of<DatabaseService>(context, listen: false);
    final states = await db.getNigerianStates();
    if (mounted) {
      setState(() {
        _states = states;
        _loadingStates = false;
      });
      if (_selectedState != null && _selectedState!.isNotEmpty) {
        _loadLgas(_selectedState!);
      }
    }
  }

  Future<void> _loadLgas(String state) async {
    setState(() {
      _loadingLgas = true;
      _lgas = [];
    });
    final db = Provider.of<DatabaseService>(context, listen: false);
    final lgas = await db.getNigerianLGAs(state);
    if (mounted) {
      setState(() {
        _lgas = lgas.isNotEmpty ? lgas : NigerianLocations.getLGAs(state);
        _loadingLgas = false;
        // Reset LGA if it's not in the new list
        if (_selectedLga != null && !_lgas.contains(_selectedLga)) {
          _selectedLga = null;
        }
      });
    }
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          _selectedImage = image;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error picking image: $e')));
      }
    }
  }

  Future<String?> _uploadImage() async {
    if (_selectedImage == null) return null;

    try {
      final databaseService = Provider.of<DatabaseService>(
        context,
        listen: false,
      );
      final imageUrl = await databaseService.uploadProfilePicture(
        widget.userId,
        _selectedImage!,
      );
      return imageUrl;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error uploading image: $e')));
      }
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Profile'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Profile Picture Section
            Center(
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 50,
                    backgroundColor: AppColors.secondary,
                    backgroundImage:
                        _selectedImage != null
                            ? FileImage(File(_selectedImage!.path))
                            : (widget.currentAvatarUrl != null &&
                                        widget.currentAvatarUrl!.isNotEmpty
                                    ? NetworkImage(widget.currentAvatarUrl!)
                                    : null)
                                as ImageProvider?,
                    child:
                        (_selectedImage == null &&
                                (widget.currentAvatarUrl == null ||
                                    widget.currentAvatarUrl!.isEmpty))
                            ? Text(
                              (widget.displayNameController.text.isNotEmpty
                                      ? widget.displayNameController.text[0]
                                      : 'U')
                                  .toUpperCase(),
                              style: const TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            )
                            : null,
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.secondary,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: IconButton(
                        icon: const HeroIcon(
                          HeroIcons.camera,
                          style: HeroIconStyle.outline,
                          size: 20,
                          color: Colors.white,
                        ),
                        onPressed: _pickImage,
                        padding: const EdgeInsets.all(8),
                        constraints: const BoxConstraints(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: widget.displayNameController,
              decoration: InputDecoration(
                labelText: 'Display Name',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: widget.usernameController,
              decoration: InputDecoration(
                labelText: 'Username',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: widget.bioController,
              decoration: InputDecoration(
                labelText: 'Bio',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            // State dropdown
            _loadingStates
                ? const LinearProgressIndicator()
                : DropdownButtonFormField<String>(
                  value: _selectedState,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'State',
                    hintText: 'Select state',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  items:
                      _states
                          .map(
                            (s) => DropdownMenuItem(value: s, child: Text(s)),
                          )
                          .toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedState = val;
                      _selectedLga = null;
                      _lgas = [];
                    });
                    if (val != null) _loadLgas(val);
                  },
                ),
            const SizedBox(height: 12),
            // LGA dropdown
            _loadingLgas
                ? const LinearProgressIndicator()
                : DropdownButtonFormField<String>(
                  value: _selectedLga,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Local Government Area (LGA)',
                    hintText:
                        _selectedState == null
                            ? 'Select state first'
                            : 'Select LGA',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  items:
                      _lgas
                          .map(
                            (l) => DropdownMenuItem(value: l, child: Text(l)),
                          )
                          .toList(),
                  onChanged:
                      _selectedState == null
                          ? null
                          : (val) => setState(() => _selectedLga = val),
                ),
            const SizedBox(height: 12),
            TextField(
              controller: widget.locationController,
              decoration: InputDecoration(
                labelText: 'Additional Location Info (optional)',
                hintText: 'e.g. street, area',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isUploading ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed:
              _isUploading
                  ? null
                  : () async {
                    setState(() => _isUploading = true);

                    final databaseService = Provider.of<DatabaseService>(
                      context,
                      listen: false,
                    );
                    try {
                      // Upload image first if selected
                      String? avatarUrl;
                      if (_selectedImage != null) {
                        avatarUrl = await _uploadImage();
                      }

                      // Update profile data
                      final updateData = {
                        'display_name': widget.displayNameController.text,
                        'username': widget.usernameController.text,
                        'bio': widget.bioController.text,
                        'location': widget.locationController.text.trim(),
                        if (_selectedState != null) 'state': _selectedState,
                        if (_selectedLga != null) 'lga': _selectedLga,
                      };

                      if (avatarUrl != null) {
                        updateData['avatar_url'] = avatarUrl;
                      }

                      await databaseService.updateProfile(
                        widget.userId,
                        updateData,
                      );

                      if (mounted) {
                        Navigator.pop(context);
                        widget.onProfileUpdated();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Profile updated successfully'),
                          ),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        setState(() => _isUploading = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error updating profile: $e')),
                        );
                      }
                    }
                  },
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.secondary),
          child:
              _isUploading
                  ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                  : const Text('Save', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final Map<String, dynamic> stat;

  const _StatCard({required this.stat});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Icon with badge
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: stat['color'].withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: HeroIcon(
                  stat['icon'],
                  style: stat['style'],
                  color: stat['color'],
                  size: 22,
                ),
              ),
              // Badge
              Positioned(
                top: -4,
                right: -4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: stat['color'],
                    borderRadius: BorderRadius.circular(10),
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 20,
                    minHeight: 16,
                  ),
                  child: Text(
                    stat['value'],
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Caption
          Text(
            stat['label'],
            style: const TextStyle(
              fontSize: 11,
              color: Colors.grey,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _InterestChip extends StatelessWidget {
  final String label;

  const _InterestChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          color: Colors.black,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _AchievementsTab extends StatelessWidget {
  final List<Map<String, dynamic>> achievements;

  const _AchievementsTab({required this.achievements});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: achievements.length,
      itemBuilder: (context, index) {
        final achievement = achievements[index];
        final isEarned = achievement['earned'] as bool;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isEarned ? Colors.white : Colors.grey[50],
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey[200]!),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color:
                      isEarned
                          ? AppColors.secondary.withOpacity(0.2)
                          : Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: HeroIcon(
                  HeroIcons.trophy,
                  style: HeroIconStyle.solid,
                  color: isEarned ? AppColors.secondary : Colors.grey[400],
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      achievement['name'],
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: isEarned ? Colors.black : Colors.grey,
                      ),
                    ),

                    Text(
                      achievement['description'],
                      style: TextStyle(
                        fontSize: 12,
                        color: isEarned ? Colors.grey[600] : Colors.grey[400],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ReviewsTab extends StatelessWidget {
  final List<Map<String, dynamic>> reviews;

  const _ReviewsTab({required this.reviews});

  @override
  Widget build(BuildContext context) {
    if (reviews.isEmpty) {
      return const Center(
        child: Text('No reviews yet', style: TextStyle(color: Colors.grey)),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: reviews.length,
      itemBuilder: (context, index) {
        final review = reviews[index];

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
                  const CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.secondary,
                    child: HeroIcon(
                      HeroIcons.user,
                      style: HeroIconStyle.outline,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),

                  const SizedBox(width: 8),

                  Text(
                    review['rater_name'] ?? 'Anonymous',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  const Spacer(),

                  Row(
                    children: List.generate(5, (i) {
                      return HeroIcon(
                        HeroIcons.star,
                        style: HeroIconStyle.solid,
                        size: 16,
                        color:
                            i < (review['score'] ?? 0)
                                ? Colors.yellow[700]
                                : Colors.grey[300],
                      );
                    }),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              Text(
                review['comment'] ?? 'No comment',
                style: const TextStyle(fontSize: 14, color: Colors.grey),
              ),

              const SizedBox(height: 8),

              Text(
                _formatDate(review['created_at']),
                style: const TextStyle(fontSize: 12, color: Colors.grey),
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
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return 'Unknown date';
    }
  }
}

class _StatsTab extends StatelessWidget {
  final Map<String, dynamic>? user;

  const _StatsTab({required this.user});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Trading History
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey[200]!),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Trading History',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 16),

                _StatRow(
                  label: 'Total Trades',
                  value: (user?['successful_trades'] ?? 0).toString(),
                ),
                _StatRow(
                  label: 'Successful',
                  value: (user?['successful_trades'] ?? 0).toString(),
                ),
                _StatRow(label: 'Cancelled', value: '2'),
                _StatRow(label: 'Success Rate', value: '95.7%', isGreen: true),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Community Impact
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey[200]!),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Community Impact',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 16),

                _StatRow(label: 'Time Bank Hours', value: '28'),
                _StatRow(label: 'Trade Coins Earned', value: '450'),
                _StatRow(label: 'People Helped', value: '15'),
                _StatRow(
                  label: 'Community Rank',
                  value: 'Top 10%',
                  isGreen: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isGreen;

  const _StatRow({
    required this.label,
    required this.value,
    this.isGreen = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 14, color: Colors.grey)),

          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: isGreen ? Colors.green : Colors.black,
            ),
          ),
        ],
      ),
    );
  }
}
