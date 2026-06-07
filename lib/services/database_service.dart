import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import '../utils/verification_guard.dart';

class DatabaseService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Profiles
  Future<Map<String, dynamic>?> getProfile(String userId) async {
    // Use maybeSingle so we gracefully handle users who don't yet have a profile row
    final response =
        await _supabase
            .from('profiles')
            .select()
            .eq('id', userId)
            .maybeSingle();
    return response;
  }

  Future<void> updateProfile(String userId, Map<String, dynamic> data) async {
    await _supabase.from('profiles').update(data).eq('id', userId);
  }

  Future<String> uploadProfilePicture(String userId, XFile image) async {
    final bytes = await image.readAsBytes();
    final fileExt = image.path.split('.').last;
    final fileName = '${DateTime.now().millisecondsSinceEpoch}.$fileExt';
    // Store files under a folder named with the userId so RLS policies like
    // auth.uid()::text = (storage.foldername(name))[1] can grant per-user access.
    final filePath = '$userId/profile-pictures/$fileName';

    // Upload to Supabase Storage (avatars bucket)
    await _supabase.storage
        .from('avatars')
        .uploadBinary(
          filePath,
          bytes,
          fileOptions: FileOptions(contentType: 'image/$fileExt', upsert: true),
        );

    // Get public URL
    final publicUrl = _supabase.storage.from('avatars').getPublicUrl(filePath);

    return publicUrl;
  }

  // Settings: User Preferences
  Future<Map<String, dynamic>?> getUserPreferences(String userId) async {
    final response =
        await _supabase
            .from('user_preferences')
            .select()
            .eq('user_id', userId)
            .maybeSingle();
    return response;
  }

  Future<void> updateUserPreferences(
    String userId,
    Map<String, dynamic> preferences,
  ) async {
    final existing = await getUserPreferences(userId);
    if (existing != null) {
      await _supabase
          .from('user_preferences')
          .update(preferences)
          .eq('user_id', userId);
    } else {
      await _supabase.from('user_preferences').insert({
        ...preferences,
        'user_id': userId,
      });
    }
  }

  // Update password (using Supabase Auth)
  Future<void> updatePassword(String newPassword) async {
    await _supabase.auth.updateUser(UserAttributes(password: newPassword));
  }

  // Delete account
  Future<void> deleteAccount(String userId) async {
    // Delete profile (cascade will handle related data)
    await _supabase.from('profiles').delete().eq('id', userId);

    // Sign out
    await _supabase.auth.signOut();
  }

  // Listings
  Future<List<Map<String, dynamic>>> getListings({
    String? category,
    String? searchQuery,
    int limit = 20,
    int offset = 0,
    String sort =
        'recent', // 'recent' | 'price_asc' | 'price_desc' | 'featured'
  }) async {
    return getAvailableListings(
      category: category,
      searchQuery: searchQuery,
      limit: limit,
      offset: offset,
      sort: sort,
    );
  }

  // Get listings that are not involved in accepted or completed trades
  Future<List<Map<String, dynamic>>> getAvailableListings({
    String? category,
    String? searchQuery,
    int limit = 20,
    int offset = 0,
    String sort = 'recent',
  }) async {
    print('DatabaseService: Fetching listings with category: $category');

    dynamic query = _supabase
        .from('listings')
        .select('''
          *,
          listing_images(url,is_primary,sort_order),
          seller:profiles!seller_id(id, display_name, average_rating, avatar_url)
        ''')
        .eq('is_available', true);

    if (category != null && category != 'All') {
      print('DatabaseService: Applying main_category filter: $category');
      query = query.eq('main_category', category);
    }

    if (searchQuery != null && searchQuery.isNotEmpty) {
      query = query.or(
        'title.ilike.%$searchQuery%,description.ilike.%$searchQuery%',
      );
    }

    // Sorting
    switch (sort) {
      case 'price_asc':
        query = query.order('price', ascending: true);
        break;
      case 'price_desc':
        query = query.order('price', ascending: false);
        break;
      case 'featured':
        query = query
            .order('is_featured', ascending: false)
            .order('created_at', ascending: false);
        break;
      default:
        query = query.order('created_at', ascending: false);
    }

    final response = await query.range(offset, offset + limit - 1);
    final listings = List<Map<String, dynamic>>.from(response);

    print(
      'DatabaseService: Found ${listings.length} listings before filtering trades',
    );

    // Filter out listings involved in accepted or completed trades
    final filteredListings = await _filterAvailableListings(listings);

    print(
      'DatabaseService: Returning ${filteredListings.length} listings after filtering trades',
    );

    return filteredListings;
  }

  // Filter out listings that are involved in accepted or completed trades
  Future<List<Map<String, dynamic>>> _filterAvailableListings(
    List<Map<String, dynamic>> listings,
  ) async {
    if (listings.isEmpty) return listings;

    try {
      // Get all accepted and completed trades
      final acceptedTrades = await _supabase
          .from('trades')
          .select('proposer_items, receiver_items')
          .eq('status', 'accepted');

      final completedTrades = await _supabase
          .from('trades')
          .select('proposer_items, receiver_items')
          .eq('status', 'completed');

      final unavailableListingIds = <int>{};

      // Process accepted trades
      for (final trade in acceptedTrades) {
        final proposerItems = trade['proposer_items'];
        if (proposerItems != null) {
          _extractListingIds(proposerItems, unavailableListingIds);
        }

        final receiverItems = trade['receiver_items'];
        if (receiverItems != null) {
          _extractListingIds(receiverItems, unavailableListingIds);
        }
      }

      // Process completed trades
      for (final trade in completedTrades) {
        final proposerItems = trade['proposer_items'];
        if (proposerItems != null) {
          _extractListingIds(proposerItems, unavailableListingIds);
        }

        final receiverItems = trade['receiver_items'];
        if (receiverItems != null) {
          _extractListingIds(receiverItems, unavailableListingIds);
        }
      }

      // Also check trade_items table
      final acceptedTradeItems = await _supabase
          .from('trade_items')
          .select('listing_id, trades!inner(status)')
          .eq('trades.status', 'accepted');

      final completedTradeItems = await _supabase
          .from('trade_items')
          .select('listing_id, trades!inner(status)')
          .eq('trades.status', 'completed');

      // Add listing IDs from trade_items table
      for (final item in [...acceptedTradeItems, ...completedTradeItems]) {
        if (item['listing_id'] != null) {
          unavailableListingIds.add(item['listing_id'] as int);
        }
      }

      // Filter out unavailable listings
      return listings
          .where((listing) => !unavailableListingIds.contains(listing['id']))
          .toList();
    } catch (e) {
      print('Error filtering available listings: $e');
      // Return original listings if filtering fails
      return listings;
    }
  }

  // Helper method to extract listing IDs from trade items (JSONB format)
  void _extractListingIds(dynamic items, Set<int> listingIds) {
    if (items == null) return;

    List<dynamic> itemList = [];
    if (items is List) {
      itemList = items;
    } else if (items is String) {
      try {
        // If it's a JSON string, try to parse it
        // For now, we'll skip string parsing as it's complex
        return;
      } catch (e) {
        return;
      }
    }

    for (final item in itemList) {
      if (item is Map<String, dynamic> && item['listing_id'] != null) {
        final listingId = item['listing_id'];
        if (listingId is int) {
          listingIds.add(listingId);
        } else if (listingId is String) {
          final parsed = int.tryParse(listingId);
          if (parsed != null) {
            listingIds.add(parsed);
          }
        }
      }
    }
  }

  // Check if a specific listing is available for trading
  Future<bool> isListingAvailable(int listingId) async {
    try {
      // Check if listing is involved in any accepted or completed trades
      final acceptedTrades = await _supabase
          .from('trades')
          .select('proposer_items, receiver_items')
          .eq('status', 'accepted');

      final completedTrades = await _supabase
          .from('trades')
          .select('proposer_items, receiver_items')
          .eq('status', 'completed');

      final unavailableListingIds = <int>{};

      // Check accepted trades
      for (final trade in acceptedTrades) {
        final proposerItems = trade['proposer_items'];
        if (proposerItems != null) {
          _extractListingIds(proposerItems, unavailableListingIds);
        }

        final receiverItems = trade['receiver_items'];
        if (receiverItems != null) {
          _extractListingIds(receiverItems, unavailableListingIds);
        }
      }

      // Check completed trades
      for (final trade in completedTrades) {
        final proposerItems = trade['proposer_items'];
        if (proposerItems != null) {
          _extractListingIds(proposerItems, unavailableListingIds);
        }

        final receiverItems = trade['receiver_items'];
        if (receiverItems != null) {
          _extractListingIds(receiverItems, unavailableListingIds);
        }
      }

      // Also check trade_items table
      final acceptedTradeItems = await _supabase
          .from('trade_items')
          .select('listing_id, trades!inner(status)')
          .eq('listing_id', listingId)
          .eq('trades.status', 'accepted');

      final completedTradeItems = await _supabase
          .from('trade_items')
          .select('listing_id, trades!inner(status)')
          .eq('listing_id', listingId)
          .eq('trades.status', 'completed');

      if (acceptedTradeItems.isNotEmpty || completedTradeItems.isNotEmpty) {
        return false; // Listing is involved in accepted/completed trade
      }

      return !unavailableListingIds.contains(listingId);
    } catch (e) {
      print('Error checking listing availability: $e');
      return true; // Default to available if check fails
    }
  }

  Future<Map<String, dynamic>> createListing(
    Map<String, dynamic> listingData,
  ) async {
    final sellerId = listingData['seller_id']?.toString();
    if (sellerId != null) {
      final metadata = listingData['metadata'];
      final metadataMarketType =
          metadata is Map ? metadata['market_type'] : null;
      final isB2B =
          listingData['business_type'] == 'B2B' ||
          listingData['is_b2b_listing'] == true ||
          metadataMarketType == 'B2B';

      if (isB2B) {
        await VerificationGuard.requireBusinessVerification(sellerId);
      } else {
        await VerificationGuard.requireAccountVerification(sellerId);
      }
    }

    final response =
        await _supabase.from('listings').insert(listingData).select().single();
    return response;
  }

  Future<Map<String, dynamic>> createTrade(
    Map<String, dynamic> tradeData,
  ) async {
    final proposerId = tradeData['proposer_id']?.toString();
    if (proposerId != null) {
      await VerificationGuard.requireAccountVerification(proposerId);
    }

    // Ensure proposer_items is properly formatted as JSONB
    if (tradeData['proposer_items'] != null) {
      // Convert to JSON string if it's a List to ensure proper JSONB storage
      if (tradeData['proposer_items'] is List) {
        // Supabase should handle this automatically, but let's be explicit
        tradeData['proposer_items'] = tradeData['proposer_items'];
      }
    }

    // Add timestamps
    final now = DateTime.now().toIso8601String();
    tradeData['created_at'] = now;
    tradeData['updated_at'] = now;

    print('Creating trade with data: $tradeData'); // Debug log

    final response =
        await _supabase.from('trades').insert(tradeData).select().single();

    // Now populate the trade_items table
    await _populateTradeItems(response['id'], tradeData);

    return response;
  }

  // Helper method to populate trade_items table when a trade is created
  Future<void> _populateTradeItems(
    String tradeId,
    Map<String, dynamic> tradeData,
  ) async {
    try {
      final List<Map<String, dynamic>> tradeItemsToInsert = [];

      // Process proposer items
      if (tradeData['proposer_items'] != null &&
          tradeData['proposer_items'] is List) {
        final proposerItems = tradeData['proposer_items'] as List;
        for (final item in proposerItems) {
          if (item is Map<String, dynamic>) {
            tradeItemsToInsert.add({
              'trade_id': tradeId,
              'listing_id':
                  item['listing_id'], // Can be null for gift cards/time banking
              'owner_id': tradeData['proposer_id'],
              'title': item['title'] ?? 'Unknown Item',
              'description': item['description'],
              'estimated_value': item['estimated_value'] ?? item['amount'],
              'condition': item['condition'],
              'images': item['images'] ?? [],
              'is_proposer_item': true,
              'created_at': DateTime.now().toIso8601String(),
            });
          }
        }
      }

      // Process receiver items (if any)
      if (tradeData['receiver_items'] != null &&
          tradeData['receiver_items'] is List) {
        final receiverItems = tradeData['receiver_items'] as List;
        for (final item in receiverItems) {
          if (item is Map<String, dynamic>) {
            tradeItemsToInsert.add({
              'trade_id': tradeId,
              'listing_id':
                  item['listing_id'], // Can be null for gift cards/time banking
              'owner_id': tradeData['receiver_id'],
              'title': item['title'] ?? 'Unknown Item',
              'description': item['description'],
              'estimated_value': item['estimated_value'] ?? item['amount'],
              'condition': item['condition'],
              'images': item['images'] ?? [],
              'is_proposer_item': false,
              'created_at': DateTime.now().toIso8601String(),
            });
          }
        }
      }

      // Insert trade items if any exist
      if (tradeItemsToInsert.isNotEmpty) {
        await _supabase.from('trade_items').insert(tradeItemsToInsert);

        print(
          'Successfully populated ${tradeItemsToInsert.length} trade items for trade $tradeId',
        );
      }
    } catch (e) {
      print('Error populating trade_items for trade $tradeId: $e');
      // Don't rethrow - trade creation should succeed even if trade_items population fails
    }
  }

  Future<Map<String, dynamic>?> getListing(int listingId) async {
    final response =
        await _supabase
            .from('listings')
            .select('''
          *,
          listing_images(url,is_primary,sort_order),
          seller:profiles!seller_id(id, display_name, average_rating, avatar_url)
        ''')
            .eq('id', listingId)
            .single();
    return response;
  }

  Future<List<Map<String, dynamic>>> getUserListings(String userId) async {
    final response = await _supabase
        .from('listings')
        .select('''
          *,
          listing_images(url,is_primary,sort_order)
        ''')
        .eq('seller_id', userId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  // Categories
  Future<List<Map<String, dynamic>>> getCategories() async {
    final response = await _supabase
        .from('categories')
        .select()
        .eq('is_active', true)
        .order('sort_order');
    return List<Map<String, dynamic>>.from(response);
  }

  // Conversations and Messages
  Future<List<Map<String, dynamic>>> getConversations(String userId) async {
    final response = await _supabase
        .from('conversations')
        .select('''
          *,
          messages!inner(
            content,
            created_at,
            sender_id
          )
        ''')
        .contains('participants', [userId])
        .eq('is_active', true)
        .order('last_message_time', ascending: false);

    final conversations = List<Map<String, dynamic>>.from(response);

    // Enrich conversations with participant profiles and unread counts
    for (var conversation in conversations) {
      final participants = List<String>.from(
        conversation['participants'] ?? [],
      );
      final otherParticipantId = participants.firstWhere(
        (id) => id != userId,
        orElse: () => participants.isNotEmpty ? participants[0] : '',
      );

      // Get other participant profile
      if (otherParticipantId.isNotEmpty) {
        try {
          final profile = await getProfile(otherParticipantId);
          conversation['other_participant_profile'] = profile;
        } catch (e) {
          print('Error fetching participant profile: $e');
          conversation['other_participant_profile'] = null;
        }
      }

      // Calculate unread count for this conversation
      try {
        final unreadCount = await _getUnreadMessageCount(
          conversation['id'],
          userId,
        );
        conversation['unread_count'] = unreadCount;
      } catch (e) {
        print('Error fetching unread count: $e');
        conversation['unread_count'] = 0;
      }
    }

    return conversations;
  }

  // Helper method to get unread message count for a conversation
  Future<int> _getUnreadMessageCount(
    String conversationId,
    String userId,
  ) async {
    try {
      final response = await _supabase
          .from('messages')
          .select('id')
          .eq('conversation_id', conversationId)
          .neq(
            'sender_id',
            userId,
          ) // Only count messages not sent by current user
          .eq('is_read', false);

      return (response as List).length;
    } catch (e) {
      print('Error getting unread message count: $e');
      return 0;
    }
  }

  // Mark messages as read when user opens a conversation
  Future<void> markMessagesAsRead(String conversationId, String userId) async {
    try {
      await _supabase
          .from('messages')
          .update({'is_read': true})
          .eq('conversation_id', conversationId)
          .neq(
            'sender_id',
            userId,
          ) // Only mark messages not sent by current user
          .eq('is_read', false);
    } catch (e) {
      print('Error marking messages as read: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getMessages(String conversationId) async {
    final response = await _supabase
        .from('messages')
        .select('''
          *,
          sender:profiles!sender_id(id, display_name, avatar_url)
        ''')
        .eq('conversation_id', conversationId)
        .order('created_at');
    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> sendMessage(
    String conversationId,
    String senderId,
    String content, {
    String? mediaUrl,
    String? mediaType,
  }) async {
    // Determine message_type based on media presence
    String messageType = 'text';
    if (mediaType != null) {
      messageType =
          mediaType; // Use the same value for both message_type and media_type
    }

    await _supabase.from('messages').insert({
      'conversation_id': conversationId,
      'sender_id': senderId,
      'content': content,
      'message_type': messageType,
      'media_url': mediaUrl,
      'media_type': mediaType,
    });
  }

  Future<String> uploadChatMedia(
    String conversationId,
    XFile file,
    String mediaType,
  ) async {
    print('🔄 Starting upload for $mediaType media...');

    final bytes = await file.readAsBytes();
    print('📁 File size: ${bytes.length} bytes');

    // Get file extension - handle web platform edge cases
    String fileExt = 'jpg'; // Default fallback
    if (file.path.isNotEmpty && file.path.contains('.')) {
      fileExt = file.path.split('.').last.toLowerCase();
    } else if (file.name.isNotEmpty && file.name.contains('.')) {
      fileExt = file.name.split('.').last.toLowerCase();
    }

    // For web, if we still don't have a proper extension, infer from media type
    if (fileExt.isEmpty || fileExt.length > 5) {
      print('⚠️ Invalid file extension detected: $fileExt, using fallback');
      switch (mediaType) {
        case 'image':
          fileExt = 'jpg';
          break;
        case 'video':
          fileExt = 'mp4';
          break;
        case 'voice':
        case 'audio':
          fileExt = 'm4a';
          break;
        default:
          fileExt = 'bin';
      }
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = '${mediaType}_$timestamp.$fileExt';
    final filePath = '$conversationId/$fileName';
    final contentType = _getContentType(mediaType, fileExt);

    print('📝 Upload details:');
    print('   - File path: $filePath');
    print('   - Content type: $contentType');
    print('   - File extension: $fileExt');

    try {
      // Upload to Supabase Storage (chat-media bucket)
      print('⬆️ Uploading to chat-media bucket...');
      await _supabase.storage
          .from('chat-media')
          .uploadBinary(
            filePath,
            bytes,
            fileOptions: FileOptions(
              contentType: contentType,
              upsert: true, // Allow overwriting if needed
            ),
          );

      print('✅ Upload successful, generating signed URL...');

      // Generate signed URL with 1 year expiration (365 days * 24 hours * 60 minutes * 60 seconds)
      final signedUrl = await _supabase.storage
          .from('chat-media')
          .createSignedUrl(filePath, 365 * 24 * 60 * 60);

      print('🔗 Generated signed URL: $signedUrl');

      // Verify the URL format
      if (signedUrl.contains('/storage/v1/object/public/')) {
        print('❌ ERROR: Generated public URL instead of signed URL!');
        print('   This indicates the bucket might be configured as public');
        print('   or the migration hasn\'t been applied correctly.');
      } else if (signedUrl.contains('/storage/v1/object/sign/')) {
        print('✅ Correct signed URL format detected');
      }

      return signedUrl;
    } catch (e) {
      print('❌ Error uploading chat media: $e');

      // Provide more specific error information
      if (e.toString().contains('bucket')) {
        print(
          '💡 Bucket error - check if chat-media bucket exists and has correct policies',
        );
      } else if (e.toString().contains('Invalid media type')) {
        print('💡 Content type error - check MIME type: $contentType');
      }

      rethrow;
    }
  }

  String _getContentType(String mediaType, String fileExt) {
    // Normalize file extension
    final ext = fileExt.toLowerCase();

    switch (mediaType) {
      case 'image':
        switch (ext) {
          case 'jpg':
          case 'jpeg':
            return 'image/jpeg';
          case 'png':
            return 'image/png';
          case 'webp':
            return 'image/webp';
          case 'gif':
            return 'image/gif';
          default:
            return 'image/jpeg'; // Default fallback
        }
      case 'video':
        switch (ext) {
          case 'mp4':
            return 'video/mp4';
          case 'mov':
            return 'video/quicktime';
          case 'avi':
            return 'video/x-msvideo';
          case 'webm':
            return 'video/webm';
          default:
            return 'video/mp4'; // Default fallback
        }
      case 'voice':
      case 'audio':
        switch (ext) {
          case 'm4a':
            return 'audio/mp4';
          case 'mp3':
            return 'audio/mpeg';
          case 'wav':
            return 'audio/wav';
          case 'ogg':
            return 'audio/ogg';
          case 'webm':
            return 'audio/webm';
          default:
            return 'audio/mp4'; // Default fallback
        }
      default:
        return 'application/octet-stream';
    }
  }

  // Time Banking
  Future<List<Map<String, dynamic>>> getTimeBankingRequests({
    String? userId,
    bool isRequester = false,
    bool isProvider = false,
    String? statusFilter,
  }) async {
    var query = _supabase.from('time_banking_requests').select('''
          *,
          requester:profiles!requester_id(id, display_name, avatar_url),
          provider:profiles!provider_id(id, display_name, avatar_url)
        ''');

    if (userId != null) {
      if (isRequester) {
        query = query.eq('requester_id', userId);
        // Apply status filter if provided for requester
        if (statusFilter != null) {
          query = query.eq('status', statusFilter);
        }
      } else if (isProvider) {
        query = query.eq('provider_id', userId);
        // Apply status filter if provided for provider
        if (statusFilter != null) {
          query = query.eq('status', statusFilter);
        }
      }
    } else {
      // If no userId provided, get all available requests (open status, no provider assigned)
      query = query.eq('status', 'open').isFilter('provider_id', null);
    }

    final response = await query.order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  // Fetch a single time banking request by its ID, including requester/provider profiles.
  Future<Map<String, dynamic>?> getTimeBankingRequestById(
    String requestId,
  ) async {
    final response =
        await _supabase
            .from('time_banking_requests')
            .select('''
          *,
          requester:profiles!requester_id(id, display_name, avatar_url),
          provider:profiles!provider_id(id, display_name, avatar_url)
        ''')
            .eq('id', requestId)
            .maybeSingle();
    return response;
  }

  Future<List<Map<String, dynamic>>> getTimeBankingTransactions(
    String userId,
  ) async {
    final response = await _supabase
        .from('time_banking_transactions')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<Map<String, dynamic>> createTimeBankingRequest(
    Map<String, dynamic> requestData,
  ) async {
    final requesterId = requestData['requester_id']?.toString();
    if (requesterId != null) {
      await VerificationGuard.requireAccountVerification(requesterId);
    }

    try {
      final response =
          await _supabase
              .from('time_banking_requests')
              .insert(requestData)
              .select()
              .single();
      return response;
    } catch (e) {
      // If the error is about missing requester_name column, retry without it
      if (e.toString().contains('column "requester_name"') &&
          requestData.containsKey('requester_name')) {
        final dataWithoutRequesterName = Map<String, dynamic>.from(requestData);
        dataWithoutRequesterName.remove('requester_name');

        final response =
            await _supabase
                .from('time_banking_requests')
                .insert(dataWithoutRequesterName)
                .select()
                .single();
        return response;
      }
      rethrow;
    }
  }

  Future<void> updateTimeBankingRequest(
    String requestId,
    Map<String, dynamic> updateData,
  ) async {
    await _supabase
        .from('time_banking_requests')
        .update(updateData)
        .eq('id', requestId);
  }

  Future<Map<String, dynamic>> createTimeBankingTransaction(
    Map<String, dynamic> transactionData,
  ) async {
    final userIds = [
      transactionData['user_id'],
      transactionData['provider_id'],
      transactionData['requester_id'],
      transactionData['from_user_id'],
      transactionData['to_user_id'],
    ].whereType<String>().toSet();

    for (final userId in userIds) {
      await VerificationGuard.requireAccountVerification(userId);
    }

    final response =
        await _supabase
            .from('time_banking_transactions')
            .insert(transactionData)
            .select()
            .single();
    return response;
  }

  // Gift Cards
  Future<List<Map<String, dynamic>>> getGiftCardTransactions(
    String userId,
  ) async {
    final response = await _supabase
        .from('gift_card_transactions')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> sendGiftCard(
    String fromUserId,
    String toUserId,
    int amount,
    String note,
  ) async {
    await VerificationGuard.requireAccountVerification(fromUserId);

    await _supabase.from('gift_card_transactions').insert({
      'from_user_id': fromUserId,
      'to_user_id': toUserId,
      'amount': amount,
      'note': note,
    });
  }

  // Favorites
  Future<List<Map<String, dynamic>>> getFavorites(String userId) async {
    final response = await _supabase
        .from('favorites')
        .select('''
          *,
          listings(*)
        ''')
        .eq('user_id', userId);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> toggleFavorite(String userId, int listingId) async {
    final existing =
        await _supabase
            .from('favorites')
            .select()
            .eq('user_id', userId)
            .eq('listing_id', listingId)
            .maybeSingle();

    if (existing != null) {
      await _supabase
          .from('favorites')
          .delete()
          .eq('user_id', userId)
          .eq('listing_id', listingId);
    } else {
      await _supabase.from('favorites').insert({
        'user_id': userId,
        'listing_id': listingId,
      });
    }
  }

  Future<String> createConversation(
    List<String> participantIds, {
    int? listingId,
    String? initialMessage,
  }) async {
    final response = await _supabase.rpc(
      'create_conversation',
      params: {
        'participant_ids': participantIds,
        'listing_id': listingId,
        'initial_message': initialMessage,
      },
    );
    return response as String;
  }

  // Ratings and Reviews
  Future<List<Map<String, dynamic>>> getUserRatings(String userId) async {
    final response = await _supabase
        .from('ratings')
        .select()
        .eq('rated_user_id', userId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> createRating(Map<String, dynamic> ratingData) async {
    await _supabase.from('ratings').insert(ratingData);
  }

  // Dashboard Stats
  Future<Map<String, dynamic>> getDashboardStats(String userId) async {
    final userListings = await getUserListings(userId);
    final activeListingsCount =
        userListings.where((listing) => listing['is_available'] == true).length;

    // Get trades by status
    final pendingTradesResponse = await _supabase
        .from('trades')
        .select()
        .or('proposer_id.eq.$userId,receiver_id.eq.$userId')
        .eq('status', 'pending');
    final pendingTradesCount = (pendingTradesResponse as List).length;

    final acceptedTradesResponse = await _supabase
        .from('trades')
        .select()
        .or('proposer_id.eq.$userId,receiver_id.eq.$userId')
        .eq('status', 'accepted');
    final acceptedTradesCount = (acceptedTradesResponse as List).length;

    final completedTradesResponse = await _supabase
        .from('trades')
        .select()
        .or('proposer_id.eq.$userId,receiver_id.eq.$userId')
        .eq('status', 'completed');
    final completedTradesCount = (completedTradesResponse as List).length;

    // Get time banking balance
    final timeTransactions = await getTimeBankingTransactions(userId);
    final timeBalance = timeTransactions.fold<double>(0.0, (sum, transaction) {
      final hours = transaction['hours'] as double? ?? 0.0;
      final type = transaction['transaction_type'];
      return type == 'earned' ? sum + hours : sum - hours;
    });

    // Get gift card balance
    final giftCardTransactions = await getGiftCardTransactions(userId);
    final giftCardBalance = giftCardTransactions.fold<int>(0, (
      sum,
      transaction,
    ) {
      final amount = transaction['amount'] as int? ?? 0;
      final fromUserId = transaction['from_user_id'];
      return fromUserId == userId ? sum - amount : sum + amount;
    });

    // Get user profile for additional stats
    final profile = await getProfile(userId);

    return {
      'active_listings': activeListingsCount,
      'pending_trades': pendingTradesCount,
      'accepted_trades': acceptedTradesCount,
      'completed_trades': completedTradesCount,
      'time_balance': timeBalance,
      'gift_card_balance': giftCardBalance,
      'coin_balance': giftCardBalance, // Alias for gift card balance
      'average_rating': profile?['average_rating'] ?? 0.0,
      'barter_score': profile?['barter_score'] ?? 0,
      'successful_trades': profile?['successful_trades'] ?? 0,
      'total_listings': userListings.length,
    };
  }

  // Recent Trades
  Future<List<Map<String, dynamic>>> getRecentTrades(
    String userId, {
    int limit = 5,
  }) async {
    final response = await _supabase
        .from('trades')
        .select('''
          *,
          proposer:profiles!proposer_id(id, display_name),
          receiver:profiles!receiver_id(id, display_name),
          trade_items(
            listing:listings(title)
          )
        ''')
        .or('proposer_id.eq.$userId,receiver_id.eq.$userId')
        .order('created_at', ascending: false)
        .limit(limit);
    return List<Map<String, dynamic>>.from(response);
  }

  // Get all user trades with enhanced information
  Future<List<Map<String, dynamic>>> getUserTrades(String userId) async {
    try {
      final response = await _supabase
          .from('trades')
          .select('''
            *,
            proposer:profiles!proposer_id(id, display_name, avatar_url),
            receiver:profiles!receiver_id(id, display_name, avatar_url),
            trade_items(
              id,
              listing_id,
              title,
              description,
              estimated_value,
              condition,
              images,
              is_proposer_item,
              listing:listings(id, title, category)
            )
          ''')
          .or('proposer_id.eq.$userId,receiver_id.eq.$userId')
          .order('created_at', ascending: false);

      final trades = List<Map<String, dynamic>>.from(response);

      // Add helper field to identify if current user is proposer
      for (var trade in trades) {
        trade['is_proposer'] = trade['proposer_id'] == userId;

        // Parse proposer_items if it's a string
        if (trade['proposer_items'] is String) {
          try {
            trade['proposer_items'] = trade['proposer_items'];
          } catch (e) {
            trade['proposer_items'] = [];
          }
        }

        // If we have trade_items from the separate table, use those instead of or in addition to proposer_items
        if (trade['trade_items'] != null && trade['trade_items'].isNotEmpty) {
          final tradeItems = trade['trade_items'] as List;

          // Separate proposer and receiver items
          final proposerItems =
              tradeItems
                  .where((item) => item['is_proposer_item'] == true)
                  .toList();
          final receiverItems =
              tradeItems
                  .where((item) => item['is_proposer_item'] == false)
                  .toList();

          // If we have items from the trade_items table, use those
          if (proposerItems.isNotEmpty) {
            trade['proposer_items'] = proposerItems;
          }
          if (receiverItems.isNotEmpty) {
            trade['receiver_items'] = receiverItems;
          }
        }
      }

      return trades;
    } catch (e) {
      print('Error fetching user trades: $e');
      return [];
    }
  }

  // Get detailed trade information
  Future<Map<String, dynamic>?> getTradeDetails(String tradeId) async {
    try {
      final response =
          await _supabase
              .from('trades')
              .select('''
            *,
            proposer:profiles!proposer_id(id, display_name, avatar_url),
            receiver:profiles!receiver_id(id, display_name, avatar_url),
            trade_items(
              id,
              listing_id,
              title,
              description,
              estimated_value,
              condition,
              images,
              is_proposer_item,
              listing:listings(id, title, category, images:listing_images(url, is_primary))
            )
          ''')
              .eq('id', tradeId)
              .single();

      // Parse proposer_items if it's a string
      if (response['proposer_items'] is String) {
        try {
          response['proposer_items'] = response['proposer_items'];
        } catch (e) {
          response['proposer_items'] = [];
        }
      }

      // If we have trade_items from the separate table, use those instead of or in addition to proposer_items
      if (response['trade_items'] != null &&
          response['trade_items'].isNotEmpty) {
        final tradeItems = response['trade_items'] as List;

        // Separate proposer and receiver items
        final proposerItems =
            tradeItems
                .where((item) => item['is_proposer_item'] == true)
                .toList();
        final receiverItems =
            tradeItems
                .where((item) => item['is_proposer_item'] == false)
                .toList();

        // If we have items from the trade_items table, use those
        if (proposerItems.isNotEmpty) {
          response['proposer_items'] = proposerItems;
        }
        if (receiverItems.isNotEmpty) {
          response['receiver_items'] = receiverItems;
        }
      }

      // Add participant names and avatars to the main response
      if (response['proposer'] != null) {
        response['proposer_name'] = response['proposer']['display_name'];
        response['proposer_avatar'] = response['proposer']['avatar_url'];
      }
      if (response['receiver'] != null) {
        response['receiver_name'] = response['receiver']['display_name'];
        response['receiver_avatar'] = response['receiver']['avatar_url'];
      }

      return response;
    } catch (e) {
      print('Error fetching trade details for ID $tradeId: $e');
      return null;
    }
  }

  // Update trade status
  Future<void> updateTradeStatus(String tradeId, String status) async {
    try {
      await _supabase
          .from('trades')
          .update({
            'status': status,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', tradeId);

      // If trade is rejected or cancelled, refund Trade Coins if applicable
      if (status == 'rejected' || status == 'cancelled') {
        await cancelTradeWithCoins(tradeId);
      }

      // Create notification for trade status change
      await _createTradeStatusNotification(tradeId, status);
    } catch (e) {
      print('Error updating trade status for ID $tradeId: $e');
      rethrow;
    }
  }

  // Create notification for trade status changes
  Future<void> _createTradeStatusNotification(
    String tradeId,
    String status,
  ) async {
    try {
      final currentUser = _supabase.auth.currentUser;
      if (currentUser == null) return;

      // Get trade details to determine recipient
      final tradeResponse =
          await _supabase
              .from('trades')
              .select('''
            *,
            proposer:profiles!proposer_id(display_name),
            receiver:profiles!receiver_id(display_name)
          ''')
              .eq('id', tradeId)
              .single();

      final isProposer = currentUser.id == tradeResponse['proposer_id'];
      final recipientId =
          isProposer
              ? tradeResponse['receiver_id']
              : tradeResponse['proposer_id'];
      final senderName =
          isProposer
              ? tradeResponse['proposer']['display_name']
              : tradeResponse['receiver']['display_name'];

      String notificationType;
      String title;
      String message;

      switch (status) {
        case 'accepted':
          notificationType = 'trade_accepted';
          title = 'Trade Accepted';
          message = '$senderName accepted your trade proposal';
          break;
        case 'rejected':
          notificationType = 'trade_rejected';
          title = 'Trade Rejected';
          message = '$senderName rejected your trade proposal';
          break;
        case 'completed':
          notificationType = 'trade_completed';
          title = 'Trade Completed';
          message = 'Trade with $senderName has been completed';
          break;
        default:
          return; // Don't create notifications for other status changes
      }

      await _supabase.from('notifications').insert({
        'user_id': recipientId,
        'type': notificationType,
        'title': title,
        'message': message,
        'metadata': {
          'trade_id': tradeId,
          'sender_id': currentUser.id,
          'sender_name': senderName,
          'status': status,
        },
        'created_at': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      print('Error creating trade status notification: $e');
      // Don't rethrow - notification failure shouldn't break trade update
    }
  }

  // Set completion code (proposer only)
  Future<void> setCompletionCode(String tradeId, String completionCode) async {
    try {
      await _supabase
          .from('trades')
          .update({
            'completion_code': completionCode,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', tradeId);

      // Create notification for receiver
      await _createCompletionCodeNotification(tradeId, 'code_set');
    } catch (e) {
      print('Error setting completion code for trade ID $tradeId: $e');
      rethrow;
    }
  }

  // Verify completion code and complete trade (receiver only)
  Future<bool> verifyCompletionCode(String tradeId, String inputCode) async {
    try {
      // Get the current trade to check the completion code
      final tradeResponse =
          await _supabase
              .from('trades')
              .select('completion_code, involves_trade_coins')
              .eq('id', tradeId)
              .single();

      final storedCode = tradeResponse['completion_code'] as String?;
      final involvesTradeCoins =
          tradeResponse['involves_trade_coins'] as bool? ?? false;

      if (storedCode == null) {
        throw Exception('No completion code set for this trade');
      }

      if (storedCode.toUpperCase() == inputCode.toUpperCase()) {
        // Codes match, complete the trade
        await _supabase
            .from('trades')
            .update({
              'status': 'completed',
              'completed_at': DateTime.now().toIso8601String(),
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', tradeId);

        // If trade involves Trade Coins, release from escrow
        if (involvesTradeCoins) {
          await completeTradeWithCoins(tradeId);
        }

        // Create completion notification
        await _createTradeStatusNotification(tradeId, 'completed');

        return true;
      } else {
        return false;
      }
    } catch (e) {
      print('Error verifying completion code for trade ID $tradeId: $e');
      rethrow;
    }
  }

  // Create notification for completion code events
  Future<void> _createCompletionCodeNotification(
    String tradeId,
    String event,
  ) async {
    try {
      final currentUser = _supabase.auth.currentUser;
      if (currentUser == null) return;

      // Get trade details
      final tradeResponse =
          await _supabase
              .from('trades')
              .select('''
            *,
            proposer:profiles!proposer_id(display_name),
            receiver:profiles!receiver_id(display_name)
          ''')
              .eq('id', tradeId)
              .single();

      final isProposer = currentUser.id == tradeResponse['proposer_id'];
      final recipientId =
          isProposer
              ? tradeResponse['receiver_id']
              : tradeResponse['proposer_id'];
      final senderName =
          isProposer
              ? tradeResponse['proposer']['display_name']
              : tradeResponse['receiver']['display_name'];

      if (event == 'code_set') {
        await _supabase.from('notifications').insert({
          'user_id': recipientId,
          'type': 'completion_code_set',
          'title': 'Completion Code Set',
          'message':
              '$senderName has set a completion code for your trade. Enter the code to complete the trade.',
          'metadata': {
            'trade_id': tradeId,
            'sender_id': currentUser.id,
            'sender_name': senderName,
          },
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    } catch (e) {
      print('Error creating completion code notification: $e');
    }
  }

  // Report a trade for dispute resolution
  Future<void> reportTrade(String tradeId, String reason) async {
    try {
      final currentUser = _supabase.auth.currentUser;
      if (currentUser == null) {
        throw Exception('User not authenticated');
      }

      // Create a report entry (you might want to create a separate reports table)
      await _supabase.from('notifications').insert({
        'user_id': 'admin', // Or a specific admin user ID
        'type': 'trade_report',
        'title': 'Trade Report',
        'message': 'Trade $tradeId reported by ${currentUser.id}: $reason',
        'metadata': {
          'trade_id': tradeId,
          'reporter_id': currentUser.id,
          'reason': reason,
          'reported_at': DateTime.now().toIso8601String(),
        },
        'created_at': DateTime.now().toIso8601String(),
      });

      // Optionally, you could also update the trade with a flag
      await _supabase
          .from('trades')
          .update({
            'metadata': {
              'reported': true,
              'report_reason': reason,
              'reported_at': DateTime.now().toIso8601String(),
            },
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', tradeId);
    } catch (e) {
      print('Error reporting trade ID $tradeId: $e');
      rethrow;
    }
  }

  // Notifications
  Future<List<Map<String, dynamic>>> getNotifications(
    String userId, {
    int limit = 50,
  }) async {
    final response = await _supabase
        .from('notifications')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(limit);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<Map<String, dynamic>?> getNotification(String notificationId) async {
    final response =
        await _supabase
            .from('notifications')
            .select()
            .eq('id', notificationId)
            .single();
    return response;
  }

  Future<void> markNotificationAsRead(String notificationId) async {
    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('id', notificationId);
  }

  Future<void> markAllNotificationsAsRead(String userId) async {
    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
  }

  Future<Map<String, dynamic>> createNotification({
    required String userId,
    required String title,
    required String message,
    required String type,
    String? referenceId,
    String? actionUrl,
    Map<String, dynamic>? metadata,
  }) async {
    final response =
        await _supabase
            .from('notifications')
            .insert({
              'user_id': userId,
              'title': title,
              'message': message,
              'type': type,
              'reference_id': referenceId,
              'action_url': actionUrl,
              'metadata': metadata,
            })
            .select()
            .single();
    return response;
  }

  Future<int> getUnreadNotificationCount(String userId) async {
    final response = await _supabase
        .from('notifications')
        .select('*')
        .eq('user_id', userId)
        .eq('is_read', false);
    return (response as List).length;
  }

  // Notification helper methods for common actions
  Future<void> createTradeRequestNotification({
    required String recipientId,
    required String senderName,
    required String listingTitle,
    required String tradeId,
  }) async {
    await createNotification(
      userId: recipientId,
      title: 'Trade Request Received',
      message: '$senderName wants to trade with you for "$listingTitle"',
      type: 'trade_request',
      referenceId: tradeId,
      metadata: {
        'sender_name': senderName,
        'listing_title': listingTitle,
        'trade_id': tradeId,
      },
    );
  }

  Future<void> createTradeAcceptedNotification({
    required String recipientId,
    required String senderName,
    required String listingTitle,
    required String tradeId,
  }) async {
    await createNotification(
      userId: recipientId,
      title: 'Trade Request Accepted',
      message: '$senderName accepted your trade request for "$listingTitle"',
      type: 'trade_accepted',
      referenceId: tradeId,
      metadata: {
        'sender_name': senderName,
        'listing_title': listingTitle,
        'trade_id': tradeId,
      },
    );
  }

  Future<void> createTradeCompletedNotification({
    required String recipientId,
    required String senderName,
    required String listingTitle,
    required String tradeId,
  }) async {
    await createNotification(
      userId: recipientId,
      title: 'Trade Completed',
      message:
          'Your trade with $senderName for "$listingTitle" has been completed',
      type: 'trade_completed',
      referenceId: tradeId,
      metadata: {
        'sender_name': senderName,
        'listing_title': listingTitle,
        'trade_id': tradeId,
      },
    );
  }

  Future<void> createMessageNotification({
    required String recipientId,
    required String senderName,
    required String listingTitle,
  }) async {
    await createNotification(
      userId: recipientId,
      title: 'New Message',
      message: 'You have a new message from $senderName about "$listingTitle"',
      type: 'new_message',
      metadata: {'sender_name': senderName, 'listing_title': listingTitle},
    );
  }

  Future<void> createRatingReceivedNotification({
    required String recipientId,
    required String senderName,
    required int rating,
  }) async {
    await createNotification(
      userId: recipientId,
      title: 'New Rating Received',
      message: 'You received a $rating-star rating from $senderName',
      type: 'rating_received',
      metadata: {'sender_name': senderName, 'rating': rating},
    );
  }

  Future<void> createTimeBankingRequestNotification({
    required String recipientId,
    required String senderName,
    required String skill,
    required String requestId,
  }) async {
    await createNotification(
      userId: recipientId,
      title: 'Time Banking Request',
      message: '$senderName is requesting your time for $skill',
      type: 'time_banking_request',
      referenceId: requestId,
      metadata: {
        'sender_name': senderName,
        'skill': skill,
        'request_id': requestId,
      },
    );
  }

  // Notification when a time banking request has been accepted by a helper.
  Future<void> createTimeBankingAcceptanceNotification({
    required String recipientId,
    required String senderName,
    required String requestTitle,
    required String requestId,
  }) async {
    await createNotification(
      userId: recipientId,
      title: 'Time Request Accepted',
      message: '$senderName accepted your time request "$requestTitle"',
      type: 'time_banking',
      referenceId: requestId,
      metadata: {
        'sender_name': senderName,
        'request_title': requestTitle,
        'request_id': requestId,
      },
    );
  }

  // Find existing conversation between two users
  Future<String?> findConversationBetweenUsers(
    String userId1,
    String userId2,
  ) async {
    try {
      final response =
          await _supabase
              .from('conversations')
              .select('id')
              .contains('participants', [userId1])
              .contains('participants', [userId2])
              .limit(1)
              .maybeSingle();

      return response?['id'];
    } catch (e) {
      print('Error finding conversation between users: $e');
      return null;
    }
  }

  // Create or find conversation for a trade
  Future<String> createTradeConversation(String tradeId) async {
    try {
      // First get trade details
      final trade = await getTradeDetails(tradeId);
      if (trade == null) {
        throw Exception('Trade not found');
      }

      final proposerId = trade['proposer_id'] as String;
      final receiverId = trade['receiver_id'] as String;

      // Check if conversation already exists for this trade
      final existingConversation =
          await _supabase
              .from('conversations')
              .select('id')
              .eq('trade_id', tradeId)
              .limit(1)
              .maybeSingle();

      if (existingConversation != null) {
        return existingConversation['id'] as String;
      }

      // Create new conversation for the trade
      final conversationId = await createConversation(
        [proposerId, receiverId],
        initialMessage:
            'Trade discussion started for: ${trade['proposer_items']?[0]?['title'] ?? 'Trade items'}',
      );

      // Update the conversation to link it to the trade
      await _supabase
          .from('conversations')
          .update({'trade_id': tradeId})
          .eq('id', conversationId);

      return conversationId;
    } catch (e) {
      print('Error creating trade conversation: $e');
      rethrow;
    }
  }

  // Find existing conversation for a trade
  Future<String?> findTradeConversation(String tradeId) async {
    try {
      final response =
          await _supabase
              .from('conversations')
              .select('id')
              .eq('trade_id', tradeId)
              .limit(1)
              .maybeSingle();

      return response?['id'];
    } catch (e) {
      print('Error finding trade conversation: $e');
      return null;
    }
  }

  // Fetch all Nigerian states from the DB (falls back to static list on error)
  Future<List<String>> getNigerianStates() async {
    try {
      final response = await _supabase
          .from('nigerian_locations')
          .select('state')
          .order('state');
      final rows = List<Map<String, dynamic>>.from(response);
      final states = rows.map((r) => r['state'] as String).toSet().toList();
      states.sort();
      return states;
    } catch (e) {
      print('Error fetching Nigerian states: $e');
      // Fallback to static list
      return [
        'Abia',
        'Adamawa',
        'Akwa Ibom',
        'Anambra',
        'Bauchi',
        'Bayelsa',
        'Benue',
        'Borno',
        'Cross River',
        'Delta',
        'Ebonyi',
        'Edo',
        'Ekiti',
        'Enugu',
        'FCT',
        'Gombe',
        'Imo',
        'Jigawa',
        'Kaduna',
        'Kano',
        'Katsina',
        'Kebbi',
        'Kogi',
        'Kwara',
        'Lagos',
        'Nasarawa',
        'Niger',
        'Ogun',
        'Ondo',
        'Osun',
        'Oyo',
        'Plateau',
        'Rivers',
        'Sokoto',
        'Taraba',
        'Yobe',
        'Zamfara',
      ];
    }
  }

  // Fetch LGAs for a given state from the DB
  Future<List<String>> getNigerianLGAs(String state) async {
    try {
      final response = await _supabase
          .from('nigerian_locations')
          .select('lga')
          .eq('state', state)
          .order('lga');
      final rows = List<Map<String, dynamic>>.from(response);
      return rows.map((r) => r['lga'] as String).toList();
    } catch (e) {
      print('Error fetching LGAs for $state: $e');
      return [];
    }
  }

  // Get smart matches based on user state, LGA, and intelligent preference analysis
  Future<List<Map<String, dynamic>>> getSmartMatches(String userId) async {
    try {
      print('🔍 Starting smart matches for user: $userId');

      // Get user's profile to get state/lga
      final userProfile = await getProfile(userId);
      final userState = userProfile?['state'] as String?;
      final userLga = userProfile?['lga'] as String?;
      final legacyLocation = userProfile?['location'] as String?;

      print(
        '📍 User location - State: $userState, LGA: $userLga, Legacy: $legacyLocation',
      );

      // Get user's listings to understand trade preferences and what they're offering
      final userListings = await getUserListings(userId);
      print('📋 User has ${userListings.length} listings');

      // Extract comprehensive preference data from user's listings
      final preferenceAnalysis = _analyzeUserPreferences(userListings);

      // Get all available listings with enhanced preference matching
      final availableListings = await _getEnhancedListingsForMatching(
        userId,
        userState,
        userLga,
        legacyLocation,
      );

      print(
        '🎯 Found ${availableListings.length} available listings for matching',
      );

      if (availableListings.isEmpty) {
        print('❌ No available listings found - trying broader search');
        // Try a broader search without strict location filtering
        final broaderListings = await _getBroaderListingsForMatching(userId);
        print('🌍 Broader search found ${broaderListings.length} listings');

        if (broaderListings.isNotEmpty) {
          // Apply scoring to broader results
          final scoredBroaderListings =
              broaderListings.map((listing) {
                final score = _calculateEnhancedSmartMatchScore(
                  listing,
                  preferenceAnalysis,
                  userState,
                  userLga,
                );
                return {...listing, 'match_score': score};
              }).toList();

          scoredBroaderListings.sort(
            (a, b) => (b['match_score'] as double).compareTo(
              a['match_score'] as double,
            ),
          );

          return scoredBroaderListings.take(10).toList();
        }

        return [];
      }

      // Apply intelligent scoring algorithm with enhanced preference matching
      final scoredListings =
          availableListings.map((listing) {
            final score = _calculateEnhancedSmartMatchScore(
              listing,
              preferenceAnalysis,
              userState,
              userLga,
            );
            return {...listing, 'match_score': score};
          }).toList();

      // Sort by score and return top matches
      scoredListings.sort(
        (a, b) =>
            (b['match_score'] as double).compareTo(a['match_score'] as double),
      );

      final topMatches = scoredListings.take(15).toList();
      print('✅ Returning ${topMatches.length} smart matches');

      return topMatches;
    } catch (e) {
      print('❌ Error getting smart matches: $e');
      return [];
    }
  }

  // Enhanced method to get listings with better preference matching
  Future<List<Map<String, dynamic>>> _getEnhancedListingsForMatching(
    String userId,
    String? userState,
    String? userLga,
    String? legacyLocation,
  ) async {
    print(
      '🔍 Getting enhanced listings - State: $userState, Legacy: $legacyLocation',
    );

    try {
      // First try: Get listings with location preference but don't make it mandatory
      dynamic query = _supabase
          .from('listings')
          .select('''
            *,
            listing_images(url, is_primary, sort_order),
            seller:profiles!seller_id(id, display_name, avatar_url, state, lga, location)
          ''')
          .eq('is_available', true)
          .neq('seller_id', userId)
          .order('created_at', ascending: false)
          .limit(100);

      final response = await query;
      var listings = List<Map<String, dynamic>>.from(response);

      print('📊 Initial query returned ${listings.length} listings');

      // Filter by location in Dart for more flexibility
      if (userState != null && userState.isNotEmpty) {
        // Prefer same state, but don't exclude others entirely
        final sameStateListings =
            listings.where((l) {
              final seller = l['seller'] as Map<String, dynamic>?;
              final sellerState = seller?['state'] as String?;
              return sellerState == userState;
            }).toList();

        print(
          '📍 Found ${sameStateListings.length} listings in same state ($userState)',
        );

        if (sameStateListings.isNotEmpty) {
          listings = sameStateListings;
        }
      } else if (legacyLocation != null && legacyLocation.isNotEmpty) {
        // Try legacy location matching
        final locationKeywords = legacyLocation.toLowerCase().split(' ');
        final locationMatches =
            listings.where((l) {
              final listingLocation =
                  (l['location'] as String? ?? '').toLowerCase();
              final sellerLocation =
                  (l['seller']?['location'] as String? ?? '').toLowerCase();

              return locationKeywords.any(
                (keyword) =>
                    listingLocation.contains(keyword) ||
                    sellerLocation.contains(keyword),
              );
            }).toList();

        print(
          '📍 Found ${locationMatches.length} listings matching legacy location ($legacyLocation)',
        );

        if (locationMatches.isNotEmpty) {
          listings = locationMatches;
        }
      }

      final filteredListings = await _filterAvailableListings(listings);
      print(
        '✅ After filtering trades: ${filteredListings.length} available listings',
      );

      return filteredListings;
    } catch (e) {
      print('❌ Error in enhanced listings query: $e');
      // Fallback to simpler query
      return _getBroaderListingsForMatching(userId);
    }
  }

  // Broader search method for when location-based search fails
  Future<List<Map<String, dynamic>>> _getBroaderListingsForMatching(
    String userId,
  ) async {
    try {
      print('🌍 Performing broader search for listings');

      final response = await _supabase
          .from('listings')
          .select('''
            *,
            listing_images(url, is_primary, sort_order),
            seller:profiles!seller_id(id, display_name, avatar_url, state, lga, location)
          ''')
          .eq('is_available', true)
          .neq('seller_id', userId)
          .order('created_at', ascending: false)
          .limit(50); // Smaller limit for broader search

      final listings = List<Map<String, dynamic>>.from(response);
      print('🌍 Broader search found ${listings.length} listings');

      return await _filterAvailableListings(listings);
    } catch (e) {
      print('❌ Error in broader search: $e');
      return [];
    }
  }

  // Analyze user's listings to extract comprehensive preference data
  Map<String, dynamic> _analyzeUserPreferences(
    List<Map<String, dynamic>> userListings,
  ) {
    final Set<String> userCategories = <String>{};
    final Set<String> userPreferences = <String>{};
    final Set<String> userOfferedItems = <String>{};
    final Set<String> userTags = <String>{};
    final Map<String, int> categoryFrequency = <String, int>{};
    final Map<String, int> preferenceFrequency = <String, int>{};
    final Map<String, int> preferenceItemFrequency = <String, int>{};

    for (final listing in userListings) {
      // Analyze categories user lists in
      final category = listing['category'] as String?;
      if (category != null && category.isNotEmpty) {
        userCategories.add(category);
        categoryFrequency[category] = (categoryFrequency[category] ?? 0) + 1;
      }

      // Analyze what user is offering (titles and descriptions)
      final title = listing['title'] as String? ?? '';
      final description = listing['description'] as String? ?? '';
      final offeredTerms = _extractKeywords('$title $description');
      userOfferedItems.addAll(offeredTerms);

      // Enhanced analysis of user's preferred items (what they want in exchange)
      final preferredItems = listing['preferred_items'];
      if (preferredItems != null) {
        List<String> items = [];
        if (preferredItems is List) {
          items = preferredItems.cast<String>();
        } else if (preferredItems is String) {
          items = [preferredItems];
        }

        for (final item in items) {
          if (item.isNotEmpty) {
            // Extract both full phrases and individual keywords
            final fullPhrase = item.toLowerCase().trim();
            userPreferences.add(fullPhrase);
            preferenceItemFrequency[fullPhrase] =
                (preferenceItemFrequency[fullPhrase] ?? 0) + 1;

            // Also extract individual keywords from the phrase
            final terms = _extractKeywords(item);
            userPreferences.addAll(terms);
            for (final term in terms) {
              preferenceFrequency[term] = (preferenceFrequency[term] ?? 0) + 1;
            }
          }
        }
      }

      // Analyze tags
      final tags = listing['tags'];
      if (tags is List) {
        for (final tag in tags) {
          if (tag is String && tag.isNotEmpty) {
            userTags.add(tag.toLowerCase());
          }
        }
      }
    }

    return {
      'categories': userCategories,
      'preferences': userPreferences,
      'offeredItems': userOfferedItems,
      'tags': userTags,
      'categoryFrequency': categoryFrequency,
      'preferenceFrequency': preferenceFrequency,
      'preferenceItemFrequency': preferenceItemFrequency,
      'totalListings': userListings.length,
    };
  }

  // Extract meaningful keywords from text
  Set<String> _extractKeywords(String text) {
    if (text.isEmpty) return <String>{};

    // Common stop words to filter out
    final stopWords = {
      'the',
      'a',
      'an',
      'and',
      'or',
      'but',
      'in',
      'on',
      'at',
      'to',
      'for',
      'of',
      'with',
      'by',
      'is',
      'are',
      'was',
      'were',
      'be',
      'been',
      'have',
      'has',
      'had',
      'do',
      'does',
      'did',
      'will',
      'would',
      'could',
      'should',
      'i',
      'you',
      'he',
      'she',
      'it',
      'we',
      'they',
      'me',
      'him',
      'her',
      'us',
      'them',
      'my',
      'your',
      'his',
      'its',
      'our',
      'their',
      'this',
      'that',
      'these',
      'those',
      'am',
      'can',
      'may',
      'might',
      'must',
      'shall',
    };

    return text
        .toLowerCase()
        .split(RegExp(r'[^\w]+'))
        .where((word) => word.length > 2 && !stopWords.contains(word))
        .toSet();
  }

  // Enhanced intelligent match score calculation with dynamic preference matching
  double _calculateEnhancedSmartMatchScore(
    Map<String, dynamic> listing,
    Map<String, dynamic> preferenceAnalysis,
    String? userState,
    String? userLga,
  ) {
    double score = 0.0;

    // Base location scoring
    final seller = listing['seller'] as Map<String, dynamic>?;
    final sellerState = seller?['state'] as String?;
    final sellerLga = seller?['lga'] as String?;

    if (userState != null && sellerState == userState) {
      score += 15.0; // Same state bonus (increased)
      if (userLga != null && sellerLga == userLga) {
        score += 15.0; // Same LGA bonus (increased)
      }
    }

    // Extract listing data for analysis
    final listingTitle = (listing['title'] as String? ?? '').toLowerCase();
    final listingDescription =
        (listing['description'] as String? ?? '').toLowerCase();
    final listingCategory = listing['category'] as String?;
    final listingTags = listing['tags'] as List? ?? [];
    final listingPreferredItems = listing['preferred_items'] as List? ?? [];

    final userCategories = preferenceAnalysis['categories'] as Set<String>;
    final userPreferences = preferenceAnalysis['preferences'] as Set<String>;
    final userOfferedItems = preferenceAnalysis['offeredItems'] as Set<String>;
    final categoryFrequency =
        preferenceAnalysis['categoryFrequency'] as Map<String, int>;
    final preferenceFrequency =
        preferenceAnalysis['preferenceFrequency'] as Map<String, int>;
    final preferenceItemFrequency =
        preferenceAnalysis['preferenceItemFrequency'] as Map<String, int>;

    // 1. ENHANCED DIRECT PREFERENCE MATCHING (Highest Priority)
    // Check if this listing matches what the user is looking for
    final listingKeywords = _extractKeywords(
      '$listingTitle $listingDescription',
    );

    // Check for exact phrase matches first (highest score)
    for (final preferencePhrase in preferenceItemFrequency.keys) {
      if (listingTitle.contains(preferencePhrase) ||
          listingDescription.contains(preferencePhrase)) {
        final frequency = preferenceItemFrequency[preferencePhrase] ?? 1;
        score += 50.0 * frequency; // Very high score for exact phrase match
      }
    }

    // Check for keyword matches
    for (final preference in userPreferences) {
      if (listingKeywords.contains(preference) ||
          listingTitle.contains(preference) ||
          listingDescription.contains(preference)) {
        final frequency = preferenceFrequency[preference] ?? 1;
        score += 30.0 * frequency; // High score for keyword match
      }
    }

    // 2. ENHANCED MUTUAL INTEREST MATCHING
    // Check if the listing owner wants what the user offers
    for (final preferredItem in listingPreferredItems) {
      if (preferredItem is String) {
        final preferredItemLower = preferredItem.toLowerCase();

        // Check for exact matches with user's offered items
        for (final offeredItem in userOfferedItems) {
          if (preferredItemLower.contains(offeredItem) ||
              offeredItem.length > 3 &&
                  preferredItemLower.contains(offeredItem)) {
            score += 40.0; // Very high score for mutual interest
          }
        }

        // Also check keywords from preferred items
        final preferredKeywords = _extractKeywords(preferredItem);
        for (final keyword in preferredKeywords) {
          if (userOfferedItems.contains(keyword)) {
            score += 35.0; // High score for keyword mutual interest
          }
        }
      }
    }

    // 3. CATEGORY MATCHING WITH ENHANCED SCORING
    if (listingCategory != null && userCategories.contains(listingCategory)) {
      final frequency = categoryFrequency[listingCategory] ?? 1;
      score += 20.0 * frequency; // Category match with frequency weighting
    }

    // 4. TAG MATCHING
    final userTags = preferenceAnalysis['tags'] as Set<String>;
    for (final tag in listingTags) {
      if (tag is String && userTags.contains(tag.toLowerCase())) {
        score += 12.0; // Tag match bonus (increased)
      }
    }

    // 5. ENHANCED SEMANTIC SIMILARITY
    // Check for related terms and synonyms
    score += _calculateEnhancedSemanticSimilarity(
      listingKeywords,
      userPreferences,
    );

    // 6. CROSS-CATEGORY PREFERENCE MATCHING
    // Check if user's preferences span multiple categories and reward diversity
    score += _calculateCrossCategoryScore(
      listingCategory,
      userCategories,
      categoryFrequency,
    );

    // 7. RECENCY BONUS
    final createdAt = DateTime.parse(listing['created_at'] as String);
    final daysSinceCreated = DateTime.now().difference(createdAt).inDays;
    if (daysSinceCreated < 3) {
      score += 8.0; // Very recent listing bonus
    } else if (daysSinceCreated < 7) {
      score += 5.0; // Recent listing bonus
    } else if (daysSinceCreated < 30) {
      score += 2.0; // Moderately recent bonus
    }

    // 8. LISTING QUALITY INDICATORS
    final hasImages = (listing['listing_images'] as List?)?.isNotEmpty ?? false;
    if (hasImages) score += 4.0;

    final hasDetailedDescription = listingDescription.length > 50;
    if (hasDetailedDescription) score += 3.0;

    final hasTags = listingTags.isNotEmpty;
    if (hasTags) score += 3.0;

    final hasPreferredItems = listingPreferredItems.isNotEmpty;
    if (hasPreferredItems) {
      score += 2.0; // Bonus for listings that specify what they want
    }

    // 9. DIVERSITY BONUS (to avoid showing only one type of item)
    if (userCategories.length > 1 && listingCategory != null) {
      final categoryRarity = 1.0 / (categoryFrequency[listingCategory] ?? 1);
      score += 8.0 * categoryRarity;
    }

    return score;
  }

  // Enhanced semantic similarity calculation
  double _calculateEnhancedSemanticSimilarity(
    Set<String> listingKeywords,
    Set<String> userPreferences,
  ) {
    double similarity = 0.0;

    // Enhanced semantic groups with more comprehensive mappings
    final semanticGroups = {
      'electronics': {
        'phone',
        'laptop',
        'computer',
        'tablet',
        'gadget',
        'device',
        'tech',
        'electronic',
        'smartphone',
        'iphone',
        'android',
        'macbook',
        'pc',
        'gaming',
        'console',
        'headphones',
        'speaker',
        'camera',
        'smartwatch',
      },
      'clothing': {
        'shirt',
        'pants',
        'dress',
        'shoes',
        'jacket',
        'clothes',
        'fashion',
        'apparel',
        'jeans',
        'sneakers',
        'boots',
        'hat',
        'cap',
        'sweater',
        'hoodie',
        'shorts',
        'skirt',
        'blouse',
        'suit',
        'tie',
        'belt',
      },
      'books': {
        'book',
        'novel',
        'textbook',
        'magazine',
        'reading',
        'literature',
        'study',
        'educational',
        'fiction',
        'non-fiction',
        'academic',
        'reference',
        'manual',
        'guide',
        'journal',
        'comic',
        'manga',
      },
      'sports': {
        'ball',
        'equipment',
        'fitness',
        'exercise',
        'sport',
        'gym',
        'athletic',
        'football',
        'basketball',
        'tennis',
        'soccer',
        'golf',
        'baseball',
        'volleyball',
        'swimming',
        'running',
        'cycling',
        'weights',
      },
      'music': {
        'guitar',
        'piano',
        'instrument',
        'music',
        'audio',
        'sound',
        'speaker',
        'drums',
        'violin',
        'keyboard',
        'microphone',
        'amplifier',
        'headphones',
        'earphones',
        'vinyl',
        'cd',
        'record',
      },
      'tools': {
        'hammer',
        'drill',
        'tool',
        'equipment',
        'hardware',
        'repair',
        'fix',
        'screwdriver',
        'wrench',
        'saw',
        'pliers',
        'toolbox',
        'construction',
        'building',
        'maintenance',
      },
      'home': {
        'furniture',
        'decor',
        'kitchen',
        'bedroom',
        'living',
        'house',
        'home',
        'chair',
        'table',
        'sofa',
        'bed',
        'lamp',
        'mirror',
        'curtain',
        'rug',
        'appliance',
        'microwave',
        'refrigerator',
      },
      'vehicle': {
        'car',
        'bike',
        'motorcycle',
        'vehicle',
        'transport',
        'auto',
        'wheel',
        'bicycle',
        'scooter',
        'truck',
        'van',
        'suv',
        'sedan',
        'parts',
        'engine',
        'tire',
        'battery',
      },
      'beauty': {
        'makeup',
        'cosmetics',
        'skincare',
        'beauty',
        'perfume',
        'cologne',
        'lipstick',
        'foundation',
        'mascara',
        'nail',
        'polish',
        'cream',
        'lotion',
        'shampoo',
        'conditioner',
      },
      'art': {
        'art',
        'painting',
        'drawing',
        'craft',
        'creative',
        'canvas',
        'brush',
        'paint',
        'sketch',
        'sculpture',
        'pottery',
        'design',
        'handmade',
        'artistic',
        'supplies',
      },
    };

    for (final group in semanticGroups.values) {
      final listingMatches = listingKeywords.intersection(group);
      final preferenceMatches = userPreferences.intersection(group);

      if (listingMatches.isNotEmpty && preferenceMatches.isNotEmpty) {
        // Higher score for more matches within the same semantic group
        final matchStrength =
            (listingMatches.length + preferenceMatches.length) / 2.0;
        similarity += 15.0 * matchStrength;
      }
    }

    return similarity;
  }

  // Get smart matches based on what the user is currently looking for
  Future<List<Map<String, dynamic>>> getSmartMatchesForCurrentNeeds(
    String userId,
  ) async {
    try {
      // Get user's most recent listings to understand current needs
      final userListings = await getUserListings(userId);
      if (userListings.isEmpty) {
        return getSmartMatches(userId); // Fall back to general smart matches
      }

      // Analyze recent listings (last 5) to understand current preferences
      final recentListings = userListings.take(5).toList();
      final currentNeeds = _analyzeCurrentUserNeeds(recentListings);

      // Get user's profile for location filtering
      final userProfile = await getProfile(userId);
      final userState = userProfile?['state'] as String?;
      final userLga = userProfile?['lga'] as String?;
      final legacyLocation = userProfile?['location'] as String?;

      // Get available listings
      final availableListings = await _getEnhancedListingsForMatching(
        userId,
        userState,
        userLga,
        legacyLocation,
      );

      // Score listings based on current needs
      final scoredListings =
          availableListings.map((listing) {
            final score = _calculateCurrentNeedsMatchScore(
              listing,
              currentNeeds,
              userState,
              userLga,
            );
            return {...listing, 'current_needs_score': score};
          }).toList();

      // Sort by score and return top matches
      scoredListings.sort(
        (a, b) => (b['current_needs_score'] as double).compareTo(
          a['current_needs_score'] as double,
        ),
      );

      return scoredListings.take(12).toList();
    } catch (e) {
      print('Error getting smart matches for current needs: $e');
      return [];
    }
  }

  // Analyze user's recent listings to understand their current needs
  Map<String, dynamic> _analyzeCurrentUserNeeds(
    List<Map<String, dynamic>> recentListings,
  ) {
    final Set<String> currentPreferences = <String>{};
    final Set<String> currentKeywords = <String>{};
    final Map<String, int> preferenceFrequency = <String, int>{};
    final Set<String> recentCategories = <String>{};

    for (final listing in recentListings) {
      // Weight more recent listings higher
      final createdAt = DateTime.parse(listing['created_at'] as String);
      final daysOld = DateTime.now().difference(createdAt).inDays;
      final recencyWeight = daysOld < 7 ? 3 : (daysOld < 30 ? 2 : 1);

      // Analyze preferred items with recency weighting
      final preferredItems = listing['preferred_items'];
      if (preferredItems != null) {
        List<String> items = [];
        if (preferredItems is List) {
          items = preferredItems.cast<String>();
        } else if (preferredItems is String) {
          items = [preferredItems];
        }

        for (final item in items) {
          if (item.isNotEmpty) {
            final fullPhrase = item.toLowerCase().trim();
            currentPreferences.add(fullPhrase);

            final keywords = _extractKeywords(item);
            currentKeywords.addAll(keywords);
            for (final keyword in keywords) {
              preferenceFrequency[keyword] =
                  (preferenceFrequency[keyword] ?? 0) + recencyWeight;
            }
          }
        }
      }

      // Track recent categories
      final category = listing['category'] as String?;
      if (category != null) {
        recentCategories.add(category);
      }
    }

    return {
      'currentPreferences': currentPreferences,
      'currentKeywords': currentKeywords,
      'preferenceFrequency': preferenceFrequency,
      'recentCategories': recentCategories,
    };
  }

  // Calculate match score based on current user needs
  double _calculateCurrentNeedsMatchScore(
    Map<String, dynamic> listing,
    Map<String, dynamic> currentNeeds,
    String? userState,
    String? userLga,
  ) {
    double score = 0.0;

    // Base location scoring
    final seller = listing['seller'] as Map<String, dynamic>?;
    final sellerState = seller?['state'] as String?;
    final sellerLga = seller?['lga'] as String?;

    if (userState != null && sellerState == userState) {
      score += 12.0; // Same state bonus
      if (userLga != null && sellerLga == userLga) {
        score += 12.0; // Same LGA bonus
      }
    }

    // Extract listing data
    final listingTitle = (listing['title'] as String? ?? '').toLowerCase();
    final listingDescription =
        (listing['description'] as String? ?? '').toLowerCase();
    final listingCategory = listing['category'] as String?;

    final currentPreferences =
        currentNeeds['currentPreferences'] as Set<String>? ?? <String>{};
    final currentKeywords =
        currentNeeds['currentKeywords'] as Set<String>? ?? <String>{};
    final preferenceFrequency =
        currentNeeds['preferenceFrequency'] as Map<String, int>? ??
        <String, int>{};
    final recentCategories =
        currentNeeds['recentCategories'] as Set<String>? ?? <String>{};

    // 1. CURRENT PREFERENCE MATCHING (Highest Priority)
    final listingKeywords = _extractKeywords(
      '$listingTitle $listingDescription',
    );

    // Check for exact preference matches
    for (final preference in currentPreferences) {
      if (listingTitle.contains(preference) ||
          listingDescription.contains(preference)) {
        score += 45.0; // Very high score for current need match
      }
    }

    // Check for keyword matches with frequency weighting
    for (final keyword in currentKeywords) {
      if (listingKeywords.contains(keyword)) {
        final frequency = preferenceFrequency[keyword] ?? 1;
        score += 30.0 * (frequency / 3.0); // Weight by frequency and recency
      }
    }

    // 2. RECENT CATEGORY MATCHING
    if (listingCategory != null && recentCategories.contains(listingCategory)) {
      score += 25.0; // Recent category interest bonus
    }

    // 3. QUALITY AND RECENCY BONUSES
    final hasImages = (listing['listing_images'] as List?)?.isNotEmpty ?? false;
    if (hasImages) score += 5.0;

    final createdAt = DateTime.parse(listing['created_at'] as String);
    final daysSinceCreated = DateTime.now().difference(createdAt).inDays;
    if (daysSinceCreated < 3) {
      score += 10.0; // Very recent listing bonus
    } else if (daysSinceCreated < 7) {
      score += 6.0; // Recent listing bonus
    }

    return score;
  }

  // Calculate cross-category preference score
  double _calculateCrossCategoryScore(
    String? listingCategory,
    Set<String> userCategories,
    Map<String, int> categoryFrequency,
  ) {
    if (listingCategory == null || userCategories.isEmpty) return 0.0;

    // Reward listings that match less frequent user categories (encourages diversity)
    if (userCategories.contains(listingCategory)) {
      final frequency = categoryFrequency[listingCategory] ?? 1;
      final diversityBonus = userCategories.length > 1 ? 5.0 : 0.0;
      return diversityBonus / frequency;
    }

    return 0.0;
  }

  // Get personalized recommendations based on a specific listing's preferred items
  Future<List<Map<String, dynamic>>> getPersonalizedRecommendations(
    String userId,
    int? basedOnListingId,
  ) async {
    try {
      // Get user's profile for location filtering
      final userProfile = await getProfile(userId);
      final userState = userProfile?['state'] as String?;
      final userLga = userProfile?['lga'] as String?;
      final legacyLocation = userProfile?['location'] as String?;

      Map<String, dynamic> targetPreferences = {};

      if (basedOnListingId != null) {
        // Get the specific listing to analyze its preferred items
        final targetListing = await getListing(basedOnListingId);
        if (targetListing != null) {
          targetPreferences = _analyzeTargetListingPreferences(targetListing);
        }
      }

      // If no specific listing or no preferences found, fall back to user's general preferences
      if (targetPreferences.isEmpty) {
        final userListings = await getUserListings(userId);
        targetPreferences = _analyzeUserPreferences(userListings);
      }

      // Get available listings for matching
      final availableListings = await _getEnhancedListingsForMatching(
        userId,
        userState,
        userLga,
        legacyLocation,
      );

      // Score listings based on how well they match the target preferences
      final scoredListings =
          availableListings.map((listing) {
            final score = _calculatePersonalizedRecommendationScore(
              listing,
              targetPreferences,
              userState,
              userLga,
            );
            return {...listing, 'recommendation_score': score};
          }).toList();

      // Sort by score and return top recommendations
      scoredListings.sort(
        (a, b) => (b['recommendation_score'] as double).compareTo(
          a['recommendation_score'] as double,
        ),
      );

      return scoredListings.take(12).toList();
    } catch (e) {
      print('Error getting personalized recommendations: $e');
      return [];
    }
  }

  // Analyze a specific listing's preferred items to understand what the owner wants
  Map<String, dynamic> _analyzeTargetListingPreferences(
    Map<String, dynamic> targetListing,
  ) {
    final Set<String> targetPreferences = <String>{};
    final Set<String> targetKeywords = <String>{};
    final Map<String, int> preferenceFrequency = <String, int>{};

    // Analyze the target listing's preferred items
    final preferredItems = targetListing['preferred_items'];
    if (preferredItems != null) {
      List<String> items = [];
      if (preferredItems is List) {
        items = preferredItems.cast<String>();
      } else if (preferredItems is String) {
        items = [preferredItems];
      }

      for (final item in items) {
        if (item.isNotEmpty) {
          // Add full phrase
          final fullPhrase = item.toLowerCase().trim();
          targetPreferences.add(fullPhrase);

          // Extract and add keywords
          final keywords = _extractKeywords(item);
          targetKeywords.addAll(keywords);
          for (final keyword in keywords) {
            preferenceFrequency[keyword] =
                (preferenceFrequency[keyword] ?? 0) + 1;
          }
        }
      }
    }

    // Also consider the listing's category and tags as potential preferences
    final category = targetListing['category'] as String?;
    if (category != null) {
      targetKeywords.add(category.toLowerCase());
    }

    final tags = targetListing['tags'] as List? ?? [];
    for (final tag in tags) {
      if (tag is String) {
        targetKeywords.add(tag.toLowerCase());
      }
    }

    return {
      'preferences': targetPreferences.union(targetKeywords),
      'keywords': targetKeywords,
      'preferenceFrequency': preferenceFrequency,
      'targetCategory': category,
    };
  }

  // Calculate recommendation score based on how well a listing matches target preferences
  double _calculatePersonalizedRecommendationScore(
    Map<String, dynamic> listing,
    Map<String, dynamic> targetPreferences,
    String? userState,
    String? userLga,
  ) {
    double score = 0.0;

    // Base location scoring
    final seller = listing['seller'] as Map<String, dynamic>?;
    final sellerState = seller?['state'] as String?;
    final sellerLga = seller?['lga'] as String?;

    if (userState != null && sellerState == userState) {
      score += 10.0; // Same state bonus
      if (userLga != null && sellerLga == userLga) {
        score += 10.0; // Same LGA bonus
      }
    }

    // Extract listing data
    final listingTitle = (listing['title'] as String? ?? '').toLowerCase();
    final listingDescription =
        (listing['description'] as String? ?? '').toLowerCase();
    final listingCategory = listing['category'] as String?;
    final listingTags = listing['tags'] as List? ?? [];

    final preferences =
        targetPreferences['preferences'] as Set<String>? ?? <String>{};
    final keywords =
        targetPreferences['keywords'] as Set<String>? ?? <String>{};
    final preferenceFrequency =
        targetPreferences['preferenceFrequency'] as Map<String, int>? ??
        <String, int>{};
    final targetCategory = targetPreferences['targetCategory'] as String?;

    // 1. DIRECT TITLE AND DESCRIPTION MATCHING
    final listingKeywords = _extractKeywords(
      '$listingTitle $listingDescription',
    );

    // Check for exact preference matches
    for (final preference in preferences) {
      if (listingTitle.contains(preference) ||
          listingDescription.contains(preference)) {
        final frequency = preferenceFrequency[preference] ?? 1;
        score += 40.0 * frequency; // High score for direct match
      }
    }

    // Check for keyword matches
    for (final keyword in keywords) {
      if (listingKeywords.contains(keyword)) {
        final frequency = preferenceFrequency[keyword] ?? 1;
        score += 25.0 * frequency;
      }
    }

    // 2. CATEGORY MATCHING
    if (targetCategory != null && listingCategory == targetCategory) {
      score += 30.0; // Category match bonus
    }

    // 3. TAG MATCHING
    for (final tag in listingTags) {
      if (tag is String && keywords.contains(tag.toLowerCase())) {
        score += 15.0; // Tag match bonus
      }
    }

    // 4. SEMANTIC SIMILARITY
    score += _calculateEnhancedSemanticSimilarity(listingKeywords, preferences);

    // 5. QUALITY INDICATORS
    final hasImages = (listing['listing_images'] as List?)?.isNotEmpty ?? false;
    if (hasImages) score += 5.0;

    final hasDetailedDescription = listingDescription.length > 50;
    if (hasDetailedDescription) score += 3.0;

    // 6. RECENCY BONUS
    final createdAt = DateTime.parse(listing['created_at'] as String);
    final daysSinceCreated = DateTime.now().difference(createdAt).inDays;
    if (daysSinceCreated < 7) {
      score += 8.0; // Recent listing bonus
    }

    return score;
  }

  // B2B Methods
  Future<List<Map<String, dynamic>>> getB2BListings({
    String? category,
    String? searchQuery,
    int limit = 20,
    int offset = 0,
    String sort = 'recent',
  }) async {
    try {
      var query = _supabase
          .from('listings')
          .select('''
            *,
            profiles!inner(
              id,
              display_name,
              user_type,
              business_name,
              business_type,
              verification_status,
              logo_url,
              banner_url
            ),
            listing_images(*)
          ''')
          .eq('business_type', 'B2B') // Use existing business_type column
          .eq('is_available', true);

      if (category != null && category != 'All') {
        query = query.eq('category', category);
      }

      if (searchQuery != null && searchQuery.isNotEmpty) {
        query = query.or(
          'title.ilike.%$searchQuery%,description.ilike.%$searchQuery%',
        );
      }

      // Apply sorting
      dynamic sortedQuery = query;
      switch (sort) {
        case 'price_asc':
          sortedQuery = query.order('price', ascending: true);
          break;
        case 'price_desc':
          sortedQuery = query.order('price', ascending: false);
          break;
        case 'featured':
          sortedQuery = query
              .order('is_featured', ascending: false)
              .order('created_at', ascending: false);
          break;
        default: // 'recent'
          sortedQuery = query.order('created_at', ascending: false);
      }

      final response = await sortedQuery.range(offset, offset + limit - 1);

      return List<Map<String, dynamic>>.from(response).map((listing) {
        // Flatten the business profile data for easier access
        final profile = listing['profiles'];
        listing['business_profile'] = profile;
        return listing;
      }).toList();
    } catch (e) {
      print('Error getting B2B listings: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>?> getBusinessProfile(String businessId) async {
    try {
      final response =
          await _supabase
              .from('profiles')
              .select()
              .eq('id', businessId)
              .eq('user_type', 'business')
              .maybeSingle();

      return response;
    } catch (e) {
      print('Error getting business profile: $e');
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getBusinessListings(
    String businessId,
  ) async {
    try {
      final response = await _supabase
          .from('listings')
          .select('''
            *,
            listing_images(*)
          ''')
          .eq('seller_id', businessId)
          .eq('is_available', true)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print('Error getting business listings: $e');
      return [];
    }
  }

  Future<void> updateBusinessVerificationStatus(
    String businessId,
    String status,
  ) async {
    try {
      await _supabase
          .from('profiles')
          .update({
            'verification_status': status,
            'verified_at':
                status == 'verified' ? DateTime.now().toIso8601String() : null,
          })
          .eq('id', businessId);
    } catch (e) {
      print('Error updating business verification status: $e');
      rethrow;
    }
  }

  // Check if user has business profile
  Future<bool> hasBusinessProfile(String userId) async {
    try {
      final profile = await getProfile(userId);
      return profile?['user_type'] == 'business';
    } catch (e) {
      print('Error checking business profile: $e');
      return false;
    }
  }

  // Get business verification status
  Future<String?> getBusinessVerificationStatus(String userId) async {
    try {
      final profile = await getProfile(userId);
      if (profile?['user_type'] == 'business') {
        return profile?['verification_status'];
      }
      return null;
    } catch (e) {
      print('Error getting business verification status: $e');
      return null;
    }
  }

  // =============================================
  // TRADE COIN MARKETPLACE METHODS
  // =============================================

  // Get trade coin pricing
  Future<List<Map<String, dynamic>>> getTradeCoinPricing() async {
    try {
      final response = await _supabase.rpc('get_trade_coin_pricing');
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print('Error getting trade coin pricing: $e');
      return [];
    }
  }

  // Get user trade coin balance
  Future<Map<String, dynamic>> getUserTradeCoinBalance(String userId) async {
    try {
      final response = await _supabase.rpc(
        'get_user_trade_coin_balance',
        params: {'user_id_param': userId},
      );

      if (response != null && response.isNotEmpty) {
        return Map<String, dynamic>.from(response[0]);
      }

      return {
        'total_balance': 0,
        'stc_balance': 0,
        'dtc_balance': 0,
        'gtc_balance': 0,
      };
    } catch (e) {
      print('Error getting user trade coin balance: $e');
      return {
        'total_balance': 0,
        'stc_balance': 0,
        'dtc_balance': 0,
        'gtc_balance': 0,
      };
    }
  }

  // Calculate trade coin order total
  Future<Map<String, dynamic>> calculateTradeCoinOrderTotal(
    String coinType,
    double hours,
  ) async {
    try {
      final response = await _supabase.rpc(
        'calculate_trade_coin_order_total',
        params: {'coin_type_param': coinType, 'hours_param': hours},
      );

      if (response != null && response.isNotEmpty) {
        return Map<String, dynamic>.from(response[0]);
      }

      throw Exception('Failed to calculate order total');
    } catch (e) {
      print('Error calculating trade coin order total: $e');
      rethrow;
    }
  }

  // Create trade coin buy order
  Future<String> createTradeCoinBuyOrder(
    String userId,
    String coinType,
    double hours, {
    String? paymentMethod,
  }) async {
    await VerificationGuard.requireAccountVerification(userId);

    try {
      final response = await _supabase.rpc(
        'create_trade_coin_buy_order',
        params: {
          'user_id_param': userId,
          'coin_type_param': coinType,
          'hours_param': hours,
          'payment_method_param': paymentMethod,
        },
      );

      return response.toString();
    } catch (e) {
      print('Error creating trade coin buy order: $e');
      rethrow;
    }
  }

  // Complete trade coin buy order
  Future<void> completeTradeCoinBuyOrder(
    String orderId, {
    String? paymentReference,
  }) async {
    try {
      await _supabase.rpc(
        'complete_trade_coin_buy_order',
        params: {
          'order_id_param': orderId,
          'payment_reference_param': paymentReference,
        },
      );
    } catch (e) {
      print('Error completing trade coin buy order: $e');
      rethrow;
    }
  }

  // Create trade coin sell order
  Future<String> createTradeCoinSellOrder(
    String userId,
    String coinType,
    double hours,
  ) async {
    await VerificationGuard.requireAccountVerification(userId);

    try {
      final response = await _supabase.rpc(
        'create_trade_coin_sell_order',
        params: {
          'user_id_param': userId,
          'coin_type_param': coinType,
          'hours_param': hours,
        },
      );

      return response.toString();
    } catch (e) {
      print('Error creating trade coin sell order: $e');
      rethrow;
    }
  }

  // Complete trade coin sell order
  Future<void> completeTradeCoinSellOrder(
    String orderId, {
    String? paymentReference,
  }) async {
    try {
      await _supabase.rpc(
        'complete_trade_coin_sell_order',
        params: {
          'order_id_param': orderId,
          'payment_reference_param': paymentReference,
        },
      );
    } catch (e) {
      print('Error completing trade coin sell order: $e');
      rethrow;
    }
  }

  // Get user trade coin orders
  Future<List<Map<String, dynamic>>> getUserTradeCoinOrders(
    String userId,
  ) async {
    try {
      final response = await _supabase
          .from('trade_coin_orders')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print('Error getting user trade coin orders: $e');
      return [];
    }
  }

  // Get user trade coin transactions
  Future<List<Map<String, dynamic>>> getUserTradeCoinTransactions(
    String userId,
  ) async {
    try {
      final response = await _supabase
          .from('trade_coin_transactions')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print('Error getting user trade coin transactions: $e');
      return [];
    }
  }

  // =============================================
  // TRADE COIN INTEGRATION FOR TRADES
  // =============================================

  // Validate Trade Coin balance
  Future<bool> validateTradeCoinBalance(
    String userId,
    String coinType,
    int amount,
  ) async {
    try {
      final response = await _supabase.rpc(
        'validate_trade_coin_balance',
        params: {
          'user_id_param': userId,
          'coin_type_param': coinType,
          'amount_param': amount,
        },
      );

      return response as bool;
    } catch (e) {
      print('Error validating trade coin balance: $e');
      return false;
    }
  }

  // Hold Trade Coins in escrow when creating a trade
  Future<String?> holdTradeCoinsInEscrow({
    required String tradeId,
    required String fromUserId,
    required String toUserId,
    required String coinType,
    required int amount,
  }) async {
    try {
      final response = await _supabase.rpc(
        'hold_trade_coins_in_escrow',
        params: {
          'trade_id_param': tradeId,
          'from_user_id_param': fromUserId,
          'to_user_id_param': toUserId,
          'coin_type_param': coinType,
          'amount_param': amount,
        },
      );

      return response as String?;
    } catch (e) {
      print('Error holding trade coins in escrow: $e');
      rethrow;
    }
  }

  // Release Trade Coins from escrow when trade completes
  Future<bool> releaseTradeCoinsFromEscrow(String escrowId) async {
    try {
      final response = await _supabase.rpc(
        'release_trade_coins_from_escrow',
        params: {'escrow_id_param': escrowId},
      );

      return response as bool;
    } catch (e) {
      print('Error releasing trade coins from escrow: $e');
      return false;
    }
  }

  // Refund Trade Coins from escrow when trade is cancelled/rejected
  Future<bool> refundTradeCoinsFromEscrow(String escrowId) async {
    try {
      final response = await _supabase.rpc(
        'refund_trade_coins_from_escrow',
        params: {'escrow_id_param': escrowId},
      );

      return response as bool;
    } catch (e) {
      print('Error refunding trade coins from escrow: $e');
      return false;
    }
  }

  // Complete trade with Trade Coins
  Future<bool> completeTradeWithCoins(String tradeId) async {
    try {
      final response = await _supabase.rpc(
        'complete_trade_with_coins',
        params: {'trade_id_param': tradeId},
      );

      return response as bool;
    } catch (e) {
      print('Error completing trade with coins: $e');
      return false;
    }
  }

  // Cancel trade with Trade Coins
  Future<bool> cancelTradeWithCoins(String tradeId) async {
    try {
      final response = await _supabase.rpc(
        'cancel_trade_with_coins',
        params: {'trade_id_param': tradeId},
      );

      return response as bool;
    } catch (e) {
      print('Error cancelling trade with coins: $e');
      return false;
    }
  }

  // Enhanced createTrade to handle Trade Coins
  Future<Map<String, dynamic>> createTradeWithCoins(
    Map<String, dynamic> tradeData,
  ) async {
    // First create the trade
    final trade = await createTrade(tradeData);

    // Check if proposer items include Trade Coins
    if (tradeData['proposer_items'] != null &&
        tradeData['proposer_items'] is List) {
      final proposerItems = tradeData['proposer_items'] as List;

      for (final item in proposerItems) {
        if (item is Map<String, dynamic> && item['type'] == 'trade_coin') {
          // Hold Trade Coins in escrow
          try {
            await holdTradeCoinsInEscrow(
              tradeId: trade['id'],
              fromUserId: tradeData['proposer_id'],
              toUserId: tradeData['receiver_id'],
              coinType: item['coin_type'],
              amount: item['amount'],
            );
          } catch (e) {
            // If escrow fails, delete the trade and rethrow
            await _supabase.from('trades').delete().eq('id', trade['id']);
            rethrow;
          }
        }
      }
    }

    return trade;
  }

  // =============================================
  // SERVICE COIN MARKETPLACE METHODS
  // =============================================

  Future<List<Map<String, dynamic>>> getServiceCoinPricing() async {
    try {
      final response = await _supabase.rpc('get_service_coin_pricing');
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print('Error getting service coin pricing: $e');
      // Fallback static pricing if RPC not yet deployed
      return [
        {
          'coin_type': 'BSC',
          'coin_name': 'Bronze Service Coin',
          'base_price_per_hour': 1500,
          'trade_fee': 150,
          'description': 'Entry-level service coin',
        },
        {
          'coin_type': 'SSC',
          'coin_name': 'Silver Service Coin',
          'base_price_per_hour': 3000,
          'trade_fee': 300,
          'description': 'Mid-tier service coin',
        },
        {
          'coin_type': 'GSC',
          'coin_name': 'Gold Service Coin',
          'base_price_per_hour': 6000,
          'trade_fee': 600,
          'description': 'Premium service coin',
        },
      ];
    }
  }

  Future<Map<String, dynamic>> getUserServiceCoinBalance(String userId) async {
    try {
      final response = await _supabase.rpc(
        'get_user_service_coin_balance',
        params: {'user_id_param': userId},
      );
      if (response != null && response.isNotEmpty) {
        return Map<String, dynamic>.from(response[0]);
      }
      return {'bsc_balance': 0, 'ssc_balance': 0, 'gsc_balance': 0};
    } catch (e) {
      print('Error getting user service coin balance: $e');
      return {'bsc_balance': 0, 'ssc_balance': 0, 'gsc_balance': 0};
    }
  }

  Future<String> createServiceCoinBuyOrder(
    String userId,
    String coinType,
    double hours, {
    String? paymentMethod,
  }) async {
    await VerificationGuard.requireAccountVerification(userId);

    try {
      final response = await _supabase.rpc(
        'create_service_coin_buy_order',
        params: {
          'user_id_param': userId,
          'coin_type_param': coinType,
          'hours_param': hours,
          'payment_method_param': paymentMethod,
        },
      );
      return response.toString();
    } catch (e) {
      print('Error creating service coin buy order: $e');
      rethrow;
    }
  }

  Future<void> completeServiceCoinBuyOrder(
    String orderId, {
    String? paymentReference,
  }) async {
    try {
      await _supabase.rpc(
        'complete_service_coin_buy_order',
        params: {
          'order_id_param': orderId,
          'payment_reference_param': paymentReference,
        },
      );
    } catch (e) {
      print('Error completing service coin buy order: $e');
      rethrow;
    }
  }

  Future<String> createServiceCoinSellOrder(
    String userId,
    String coinType,
    double hours,
  ) async {
    await VerificationGuard.requireAccountVerification(userId);

    try {
      final response = await _supabase.rpc(
        'create_service_coin_sell_order',
        params: {
          'user_id_param': userId,
          'coin_type_param': coinType,
          'hours_param': hours,
        },
      );
      return response.toString();
    } catch (e) {
      print('Error creating service coin sell order: $e');
      rethrow;
    }
  }

  Future<void> completeServiceCoinSellOrder(
    String orderId, {
    String? paymentReference,
  }) async {
    try {
      await _supabase.rpc(
        'complete_service_coin_sell_order',
        params: {
          'order_id_param': orderId,
          'payment_reference_param': paymentReference,
        },
      );
    } catch (e) {
      print('Error completing service coin sell order: $e');
      rethrow;
    }
  }

  Future<bool> validateServiceCoinBalance(
    String userId,
    String coinType,
    int amount,
  ) async {
    try {
      final response = await _supabase.rpc(
        'validate_service_coin_balance',
        params: {
          'user_id_param': userId,
          'coin_type_param': coinType,
          'amount_param': amount,
        },
      );
      return response as bool;
    } catch (e) {
      print('Error validating service coin balance: $e');
      return false;
    }
  }

  Future<String?> holdServiceCoinsInEscrow({
    required String tradeId,
    required String fromUserId,
    required String toUserId,
    required String coinType,
    required int amount,
  }) async {
    try {
      final response = await _supabase.rpc(
        'hold_service_coins_in_escrow',
        params: {
          'trade_id_param': tradeId,
          'from_user_id_param': fromUserId,
          'to_user_id_param': toUserId,
          'coin_type_param': coinType,
          'amount_param': amount,
        },
      );
      return response as String?;
    } catch (e) {
      print('Error holding service coins in escrow: $e');
      rethrow;
    }
  }

  Future<bool> completeTradeWithServiceCoins(String tradeId) async {
    try {
      final response = await _supabase.rpc(
        'complete_trade_with_service_coins',
        params: {'trade_id_param': tradeId},
      );
      return response as bool;
    } catch (e) {
      print('Error completing trade with service coins: $e');
      return false;
    }
  }

  Future<bool> cancelTradeWithServiceCoins(String tradeId) async {
    try {
      final response = await _supabase.rpc(
        'cancel_trade_with_service_coins',
        params: {'trade_id_param': tradeId},
      );
      return response as bool;
    } catch (e) {
      print('Error cancelling trade with service coins: $e');
      return false;
    }
  }

  Future<Map<String, dynamic>> createTradeWithServiceCoins(
    Map<String, dynamic> tradeData,
  ) async {
    final trade = await createTrade(tradeData);

    if (tradeData['proposer_items'] != null &&
        tradeData['proposer_items'] is List) {
      final proposerItems = tradeData['proposer_items'] as List;
      for (final item in proposerItems) {
        if (item is Map<String, dynamic> && item['type'] == 'service_coin') {
          try {
            await holdServiceCoinsInEscrow(
              tradeId: trade['id'],
              fromUserId: tradeData['proposer_id'],
              toUserId: tradeData['receiver_id'],
              coinType: item['coin_type'],
              amount: item['amount'],
            );
          } catch (e) {
            await _supabase.from('trades').delete().eq('id', trade['id']);
            rethrow;
          }
        }
      }
    }

    return trade;
  }

  // App Update Management
  Future<Map<String, dynamic>?> getLatestAppVersion() async {
    try {
      final response = await _supabase.rpc('get_latest_app_version');

      if (response != null && response.isNotEmpty) {
        return response[0] as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      print('Error getting latest app version: $e');
      return null;
    }
  }

  Future<void> dismissUpdateVersion(String userId, String versionNumber) async {
    try {
      await _supabase.from('user_update_dismissals').upsert({
        'user_id': userId,
        'version_number': versionNumber,
      });
    } catch (e) {
      print('Error dismissing update version: $e');
    }
  }

  Future<List<String>> getUserDismissedVersions(String userId) async {
    try {
      final response = await _supabase
          .from('user_update_dismissals')
          .select('version_number')
          .eq('user_id', userId);

      return response
          .map<String>((item) => item['version_number'] as String)
          .toList();
    } catch (e) {
      print('Error getting dismissed versions: $e');
      return [];
    }
  }
}
