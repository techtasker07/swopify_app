# Unread Badges Implementation for Messages Screen

## Overview
This implementation adds unread message badges to the messaging screen, showing users which conversations have unread messages and how many unread messages each conversation contains.

## Features Implemented

### 1. Unread Count Calculation
- **Database Method**: Added `_getUnreadMessageCount()` to calculate unread messages per conversation
- **Logic**: Counts messages where `is_read = false` and `sender_id != current_user_id`
- **Integration**: Integrated into `getConversations()` method to include unread counts

### 2. Visual Unread Badges
- **Badge Display**: Shows blue circular badge with unread count
- **Positioning**: Appears at the end of the last message line
- **Styling**: Blue background (#3B82F6) with white text, rounded corners
- **Conditional**: Only shows when `unread_count > 0`

### 3. Mark as Read Functionality
- **Auto-mark**: Messages automatically marked as read when user opens conversation
- **Database Method**: Added `markMessagesAsRead()` to update message read status
- **Integration**: Called in chat screen's `_loadMessages()` method

### 4. Real-time Updates
- **Refresh Logic**: Conversations list refreshes when returning from chat
- **State Management**: Unread counts update after marking messages as read
- **User Experience**: Badges disappear after viewing messages

## Technical Implementation

### Database Service Changes

#### Enhanced `getConversations()` Method
```dart
Future<List<Map<String, dynamic>>> getConversations(String userId) async {
  // ... existing conversation loading logic ...
  
  // Calculate unread count for each conversation
  for (var conversation in conversations) {
    try {
      final unreadCount = await _getUnreadMessageCount(conversation['id'], userId);
      conversation['unread_count'] = unreadCount;
    } catch (e) {
      conversation['unread_count'] = 0;
    }
  }
  
  return conversations;
}
```

#### New Helper Method
```dart
Future<int> _getUnreadMessageCount(String conversationId, String userId) async {
  final response = await _supabase
      .from('messages')
      .select('id')
      .eq('conversation_id', conversationId)
      .neq('sender_id', userId) // Only count messages from others
      .eq('is_read', false);
  
  return (response as List).length;
}
```

#### Mark as Read Method
```dart
Future<void> markMessagesAsRead(String conversationId, String userId) async {
  await _supabase
      .from('messages')
      .update({'is_read': true})
      .eq('conversation_id', conversationId)
      .neq('sender_id', userId) // Only mark messages from others
      .eq('is_read', false);
}
```

### Chat Screen Changes

#### Enhanced `_loadMessages()` Method
```dart
Future<void> _loadMessages() async {
  // ... existing message loading logic ...
  
  // Mark messages as read when user opens conversation
  if (authProvider.user != null) {
    await databaseService.markMessagesAsRead(widget.conversationId, authProvider.user!.id);
  }
  
  // ... rest of method ...
}
```

### Messaging Screen Changes

#### Badge Display in `_ConversationTile`
```dart
// Existing badge code (already present)
if (conversation['unread_count'] != null && conversation['unread_count'] > 0)
  Container(
    margin: const EdgeInsets.only(left: 8),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: const BoxDecoration(
      color: Color(0xFF3B82F6),
      borderRadius: BorderRadius.all(Radius.circular(12)),
    ),
    child: Text(
      conversation['unread_count'].toString(),
      style: const TextStyle(
        fontSize: 12,
        color: Colors.white,
        fontWeight: FontWeight.bold,
      ),
    ),
  ),
```

#### Refresh Logic
```dart
// Navigate to chat and refresh when returning
onTap: () async {
  await context.push('/chat/${conversation['id']}');
  _refreshConversations(); // Refresh to update unread counts
},
```

## Database Schema Utilization

### Messages Table
```sql
CREATE TABLE messages (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    conversation_id UUID NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
    sender_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    content TEXT NOT NULL,
    is_read BOOLEAN DEFAULT FALSE, -- Used for unread tracking
    -- ... other fields
);
```

### Key Points
- `is_read` defaults to `FALSE` for new messages
- Only messages where `sender_id != current_user_id` are counted as unread
- Messages are marked as read when user opens the conversation

## User Experience Flow

### Before Opening Chat
1. User sees conversations list
2. Conversations with unread messages show blue badge with count
3. Badge clearly indicates which chats need attention

### Opening Chat
1. User taps on conversation with unread badge
2. Chat screen opens and loads messages
3. All unread messages from other participants are marked as read
4. User can view and respond to messages

### Returning to Messages
1. User returns to messages screen
2. Conversations list refreshes automatically
3. Previously unread conversation no longer shows badge
4. Other conversations may still show unread badges

## Benefits

### For Users
- **Clear Visual Indicators**: Easy to see which chats have new messages
- **Message Count**: Know exactly how many unread messages in each chat
- **Automatic Updates**: Badges disappear after reading messages
- **No Manual Action**: No need to manually mark messages as read

### For App Experience
- **Improved Engagement**: Users more likely to respond to messages
- **Better Organization**: Easy to prioritize conversations
- **Standard Behavior**: Follows common messaging app patterns
- **Real-time Feel**: Updates reflect current state

## Testing Scenarios

### Scenario 1: New Message Received
1. User A sends message to User B
2. User B sees unread badge (1) on conversation with User A
3. User B opens chat → badge disappears
4. User B returns to messages → no badge shown

### Scenario 2: Multiple Unread Messages
1. User A sends 3 messages to User B
2. User B sees unread badge (3) on conversation
3. User B opens chat → all 3 messages marked as read
4. Badge disappears immediately

### Scenario 3: Multiple Conversations
1. User has unread messages in 2 different conversations
2. Both conversations show unread badges
3. User opens first conversation → that badge disappears
4. Second conversation still shows unread badge
5. User opens second conversation → second badge disappears

## Files Modified

1. **lib/services/database_service.dart**
   - Enhanced `getConversations()` to include unread counts
   - Added `_getUnreadMessageCount()` helper method
   - Added `markMessagesAsRead()` method

2. **lib/screens/chat_screen.dart**
   - Modified `_loadMessages()` to mark messages as read

3. **lib/screens/messaging_screen.dart**
   - Added `_refreshConversations()` method
   - Updated navigation to refresh conversations after chat

## Future Enhancements

### Potential Improvements
- **Push Notifications**: Integrate with notification system for new messages
- **Real-time Updates**: Use Supabase real-time subscriptions for live updates
- **Read Receipts**: Show when messages have been read by recipients
- **Typing Indicators**: Show when other user is typing
- **Message Status**: Delivered, read, etc. indicators per message

### Performance Optimizations
- **Batch Queries**: Optimize unread count calculation for multiple conversations
- **Caching**: Cache unread counts to reduce database queries
- **Pagination**: Handle large numbers of conversations efficiently

This implementation provides a solid foundation for unread message tracking while maintaining good performance and user experience.