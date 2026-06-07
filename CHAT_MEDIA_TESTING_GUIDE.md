# Chat Media Functionality Testing Guide

## Overview
This guide covers testing the newly implemented media functionality in the chat system, including image sharing, video sharing, and voice note recording/playback.

## Prerequisites

### 1. Database Migration
Ensure the chat media migration has been applied:
```sql
-- Run the chat_media_migration.sql script in your Supabase SQL editor
```

### 2. Storage Bucket
Verify the `chat-media` bucket exists in Supabase Storage with proper RLS policies.

### 3. Permissions
Ensure the app has the following permissions:
- **Camera access** (for taking photos)
- **Photo library access** (for selecting images/videos)
- **Microphone access** (for voice recording)

## Testing Scenarios

### 1. Image Sharing

#### Test Case 1.1: Share from Gallery
1. Open a chat conversation
2. Tap the attachment (📎) button
3. Select "Gallery" from the media picker
4. Choose an image from the device gallery
5. **Expected**: Image uploads and displays in chat bubble
6. **Verify**: Image loads properly and is viewable

#### Test Case 1.2: Take Photo with Camera
1. Open a chat conversation
2. Tap the attachment (📎) button
3. Select "Camera" from the media picker
4. Take a photo using the camera
5. **Expected**: Photo uploads and displays in chat bubble
6. **Verify**: Photo quality is acceptable and loads properly

#### Test Case 1.3: Image Loading States
1. Send an image in a chat
2. **Verify**: Loading indicator shows while uploading
3. **Verify**: Progress indicator shows during image load
4. **Verify**: Error state displays if image fails to load

### 2. Video Sharing

#### Test Case 2.1: Share Video from Gallery
1. Open a chat conversation
2. Tap the attachment (📎) button
3. Select "Video" from the media picker
4. Choose a video from the device gallery
5. **Expected**: Video uploads and shows video placeholder with play button
6. **Verify**: Video message displays correctly

#### Test Case 2.2: Video Upload Limits
1. Try to upload a video longer than 5 minutes
2. **Expected**: Video picker should limit duration to 5 minutes
3. **Verify**: Large videos are handled appropriately

### 3. Voice Notes

#### Test Case 3.1: Record Voice Note
1. Open a chat conversation
2. Ensure text input is empty (microphone button visible)
3. Tap and hold the microphone button
4. **Expected**: Recording starts, red indicator appears
5. Speak for a few seconds
6. Release the microphone button
7. **Expected**: Voice note uploads and displays with play controls

#### Test Case 3.2: Voice Note Playback
1. Send a voice note (as per Test Case 3.1)
2. Tap the play button on the voice note
3. **Expected**: Audio plays with progress indicator
4. **Verify**: Play/pause button toggles correctly
5. **Verify**: Progress bar shows playback position
6. **Verify**: Duration displays correctly

#### Test Case 3.3: Recording States
1. Start recording a voice note
2. **Verify**: Recording timer shows elapsed time
3. **Verify**: Recording indicator is visible
4. **Verify**: Text input is disabled during recording
5. **Verify**: Send button changes to stop button

### 4. Message Input Behavior

#### Test Case 4.1: Input State Management
1. **With empty text**: Microphone button should be visible
2. **With text**: Send button should be visible
3. **During recording**: Stop button should be visible
4. **During media upload**: All inputs should be disabled with progress indicator

#### Test Case 4.2: Media Picker
1. Tap attachment button
2. **Verify**: Modal shows with Camera, Gallery, and Video options
3. **Verify**: Each option has appropriate icon and label
4. **Verify**: Modal can be dismissed by tapping outside

### 5. Message Display

#### Test Case 5.1: Message Bubble Styling
1. Send different types of media messages
2. **Verify**: Media messages have appropriate bubble styling
3. **Verify**: Sender's messages appear on right with gradient
4. **Verify**: Received messages appear on left with white background

#### Test Case 5.2: Message Metadata
1. Send media messages
2. **Verify**: Timestamp displays correctly
3. **Verify**: Read receipts show for sent messages
4. **Verify**: Sender name shows for received messages

### 6. Error Handling

#### Test Case 6.1: Upload Failures
1. Simulate network issues during media upload
2. **Expected**: Error message displays
3. **Verify**: User can retry the upload
4. **Verify**: App doesn't crash on upload failure

#### Test Case 6.2: Playback Failures
1. Send a voice note, then simulate network issues
2. Try to play the voice note
3. **Expected**: Error message displays
4. **Verify**: App handles playback errors gracefully

#### Test Case 6.3: Permission Denials
1. Deny camera permission, try to take photo
2. **Expected**: Permission request message shows
3. Deny microphone permission, try to record voice note
4. **Expected**: Permission request message shows

### 7. Performance Testing

#### Test Case 7.1: Large Media Files
1. Upload large images (close to size limits)
2. **Verify**: Upload completes successfully
3. **Verify**: Images are compressed appropriately
4. **Verify**: App remains responsive during upload

#### Test Case 7.2: Multiple Media Messages
1. Send multiple media messages in quick succession
2. **Verify**: All messages upload correctly
3. **Verify**: Messages display in correct order
4. **Verify**: No memory leaks or performance issues

### 8. Cross-Platform Testing

#### Test Case 8.1: Android Specific
1. Test on various Android versions
2. **Verify**: File picker works correctly
3. **Verify**: Permissions are requested properly
4. **Verify**: Audio recording uses correct format

#### Test Case 8.2: iOS Specific
1. Test on various iOS versions
2. **Verify**: Photo library access works
3. **Verify**: Camera integration works
4. **Verify**: Audio recording permissions work

## Common Issues and Solutions

### Issue 1: Images Not Loading
- **Cause**: Storage bucket permissions
- **Solution**: Verify RLS policies in Supabase Storage
- **Check**: Ensure user is participant in conversation

### Issue 2: Voice Recording Not Working
- **Cause**: Missing microphone permissions
- **Solution**: Check app permissions in device settings
- **Check**: Verify `record` package is properly configured

### Issue 3: Upload Failures
- **Cause**: Network connectivity or storage limits
- **Solution**: Check network connection and storage quota
- **Check**: Verify Supabase project limits

### Issue 4: Audio Playback Issues
- **Cause**: Audio format compatibility
- **Solution**: Ensure using supported audio formats (m4a, mp3)
- **Check**: Verify `just_audio` package configuration

## Success Criteria

✅ **All media types upload successfully**
✅ **Media messages display correctly in chat**
✅ **Voice notes record and play properly**
✅ **Error states are handled gracefully**
✅ **Performance remains smooth with media**
✅ **Permissions are requested appropriately**
✅ **Cross-platform compatibility works**

## Reporting Issues

When reporting issues, include:
1. Device type and OS version
2. Steps to reproduce
3. Expected vs actual behavior
4. Screenshots/videos if applicable
5. Console logs if available

## Next Steps

After successful testing:
1. Deploy to staging environment
2. Conduct user acceptance testing
3. Monitor performance metrics
4. Gather user feedback
5. Plan any necessary optimizations