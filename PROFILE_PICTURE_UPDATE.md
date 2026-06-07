# Profile Picture Upload Feature

## Overview
The profile screen has been updated to allow users to upload and update their profile picture with instant preview.

## Changes Made

### 1. Profile Screen (`lib/screens/profile_screen.dart`)
- Added `dart:io` and `image_picker` imports for image handling
- Created `_EditProfileDialog` as a StatefulWidget to manage image selection state
- Added image picker functionality with camera button overlay on avatar
- Implemented instant preview of selected image before upload
- Added loading state during image upload
- Updated main profile display to show avatar image from database

### 2. Database Service (`lib/services/database_service.dart`)
- Added `uploadProfilePicture` method that:
  - Accepts user ID and XFile image
  - Uploads image to Supabase Storage in `avatars` bucket under `profile-pictures/` folder
  - Returns public URL of uploaded image
  - Handles file naming with timestamp to avoid conflicts

### 3. Features
- **Image Selection**: Users can tap the camera icon to select an image from gallery
- **Instant Preview**: Selected image is displayed immediately in the dialog
- **Upload & Save**: Image is uploaded to Supabase Storage when user clicks Save
- **Database Update**: Profile is updated with the new avatar URL
- **Display**: Profile screen displays the uploaded avatar image
- **Fallback**: Shows initial letter if no avatar is uploaded

## Usage

1. Navigate to Profile Screen
2. Click "Edit Profile" button
3. Click the camera icon on the avatar
4. Select an image from gallery
5. Preview appears instantly
6. Click "Save" to upload and update profile
7. Profile picture updates on the main profile screen

## Technical Details

### Image Upload Process
1. User selects image using ImagePicker
2. Image is stored temporarily as XFile
3. On save, image bytes are read
4. File is uploaded to Supabase Storage (`avatars` bucket)
5. Public URL is retrieved
6. Profile is updated with avatar_url field
7. UI refreshes to show new avatar

### Storage Structure
- Bucket: `avatars`
- Path: `profile-pictures/{userId}-{timestamp}.{ext}`

### Dependencies Used
- `image_picker`: ^1.1.2 (for selecting images)
- `supabase_flutter`: ^2.8.3 (for storage and database)

## Prerequisites

### Supabase Setup Required
You need to create an `avatars` bucket in your Supabase Storage:

1. Go to Supabase Dashboard → Storage
2. Create a new bucket named `avatars`
3. Set bucket to "Public" for public URL access
4. Add RLS policies as needed for your security requirements

### Recommended RLS Policies
```sql
-- Allow authenticated users to upload their own profile pictures
CREATE POLICY "Users can upload their own avatar"
ON storage.objects FOR INSERT
TO authenticated
WITH CHECK (bucket_id = 'avatars' AND auth.uid()::text = (storage.foldername(name))[1]);

-- Allow public read access to avatars
CREATE POLICY "Public can view avatars"
ON storage.objects FOR SELECT
TO public
USING (bucket_id = 'avatars');

-- Allow users to update their own avatar
CREATE POLICY "Users can update their own avatar"
ON storage.objects FOR UPDATE
TO authenticated
USING (bucket_id = 'avatars' AND auth.uid()::text = (storage.foldername(name))[1]);
```

## Future Enhancements
- Add image cropping functionality
- Implement image compression before upload
- Add option to take photo with camera
- Add ability to remove/delete profile picture
- Show upload progress indicator
- Add image validation (size, format)

