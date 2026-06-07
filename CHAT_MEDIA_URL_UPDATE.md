# Chat Media URL Generation Update

## Problem
The `chat-media` storage bucket is private (which is correct for security), but the code was using `getPublicUrl()` to generate URLs. This doesn't work for private buckets and requires signed URLs with expiration periods.

## Solution Implemented

### 1. Updated `uploadChatMedia()` Method
**File:** `lib/services/database_service.dart`

Changed from using `getPublicUrl()` to `createSignedUrl()` with **1-year expiration**:

```dart
// OLD CODE (doesn't work with private buckets)
final url = _supabase.storage
    .from('chat-media')
    .getPublicUrl(filePath);

// NEW CODE (generates signed URL with 1-year expiration)
final signedUrl = await _supabase.storage
    .from('chat-media')
    .createSignedUrl(filePath, 365 * 24 * 60 * 60); // 1 year in seconds
```

### 2. Added Helper Methods

#### `regenerateChatMediaUrl(String filePath)`
Regenerates a signed URL for an existing media file with 1-year expiration. Useful if you need to refresh URLs that are about to expire.

```dart
final newUrl = await databaseService.regenerateChatMediaUrl('conversation-id/image_123456.jpg');
```

#### `updateExistingMediaUrls()`
Utility method to batch update all existing messages in the database that have old public URLs, converting them to signed URLs with 1-year expiration.

```dart
await databaseService.updateExistingMediaUrls();
```

## Impact

### New Media Uploads
All new images, videos, and voice notes uploaded through the chat will automatically receive signed URLs with 1-year expiration.

### Existing Media
If you have existing media in the database with old public URLs, you have two options:

1. **Let them expire naturally** - New uploads will work correctly, old media may fail to load
2. **Run the migration** - Call `updateExistingMediaUrls()` to update all existing media URLs

## URL Expiration Management

### 1-Year Expiration Period
- URLs are valid for **365 days** (31,536,000 seconds)
- After 1 year, URLs will expire and need to be regenerated
- This is a security best practice for private media

### Future URL Regeneration
If you need to regenerate URLs before they expire (e.g., for maintenance or security updates), you can:

1. Use the `regenerateChatMediaUrl()` method for individual files
2. Use the `updateExistingMediaUrls()` method for batch updates
3. Set up a scheduled job to regenerate URLs periodically (e.g., every 11 months)

## Testing

### Test New Uploads
1. Open a chat conversation
2. Upload an image, video, or voice note
3. Verify the media displays correctly
4. Check the database - the `media_url` should contain a signed URL with `token=` parameter

### Test Existing Media (if applicable)
1. Run the migration: `await databaseService.updateExistingMediaUrls()`
2. Open chats with existing media
3. Verify all media loads correctly

## Other Storage Buckets

### Not Changed
The following buckets were **not modified** as they appear to be public buckets:

- **avatars** - Profile pictures (public)
- **listing-images** - Product/service listing images (public)

These continue to use `getPublicUrl()` which is appropriate for public buckets.

## Security Notes

- Private bucket + signed URLs = Only authorized users can access media
- 1-year expiration balances security with user experience
- RLS (Row Level Security) policies should still be in place on the storage bucket
- Consider implementing URL refresh logic before the 1-year expiration

## Next Steps

1. ✅ Code updated to generate signed URLs for new uploads
2. ⚠️ **Optional:** Run `updateExistingMediaUrls()` if you have existing media
3. ⚠️ **Recommended:** Set up a scheduled job to regenerate URLs every 11 months
4. ✅ Test new media uploads in chat
5. ✅ Verify media displays correctly in message bubbles
