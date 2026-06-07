# Create Listing Screen Redesign

## Overview
The create listing screen has been redesigned to match the sample TSX UI and include comprehensive trade preferences including the "what are you looking for" field.

## Key Changes

### 1. **New Image Upload Section**
- Added image picker functionality with support for up to 8 photos
- Grid layout (4 columns) displaying selected images
- Remove image functionality with close button on each image
- First photo automatically becomes the cover image
- Visual feedback with upload button

### 2. **Enhanced Form Structure**
The screen now follows a card-based layout with five main sections:

#### a. Photos Section
- Upload up to 8 images
- Preview selected images in a grid
- Remove individual images
- Helper text: "Add up to 8 photos. First photo will be the cover."

#### b. Listing Type Selector
- Choose between "Physical Item" or "Service"
- Visual card selection with icons
- Dynamic category selection based on type

#### c. Basic Information
- Title (required, min 5 characters)
- Description (required, min 20 characters)
- Category (dropdown based on listing type)

#### d. Item/Service Details
- **For Physical Items:**
  - Condition (Brand New, Like New, Good, Fair, Poor)
  - Estimated Value (₦)
  - Location
  - Tags (optional, comma-separated)

- **For Services:**
  - Service Duration (30 min to Full Day)
  - Estimated Value (₦)
  - Location
  - Tags (optional, comma-separated)

#### e. **NEW: Trade Preferences Section** ⭐
This is the major addition based on the TSX sample:

- **"What are you looking for?"** - Multi-line text field where listers can specify what they want in exchange
  - Example: "Looking for vintage records, hiking equipment, or design books"
  - Stored in the `preferred_items` database field

- **Checkbox Options:**
  - ✅ "Open to all trade offers" (default: unchecked)
  - ✅ "Accept Trade Coins as partial payment" (default: checked)
  - ✅ "Accept Time Credits" (default: checked)

### 3. **Database Integration**
The form now populates the following database fields:

```dart
{
  'seller_id': user.id,
  'title': _titleController.text.trim(),
  'description': _descriptionController.text.trim(),
  'category': _selectedCategory,
  'listing_type': _listingType,
  'type': 'item' or 'service',
  'price': double,
  'location': _locationController.text.trim(),
  'is_available': true,
  'tags': ['tag1', 'tag2', ...],
  'preferred_items': [preferredItems],
  'metadata': {
    'open_to_all_offers': bool,
    'accept_trade_coins': bool,
    'accept_time_credits': bool,
  },
  'condition': 'Good' (for items only),
  'duration_hours': double (for services only),
}
```

### 4. **Technical Implementation**

#### New Controllers
```dart
final _tagsController = TextEditingController();
final _lookingForController = TextEditingController();
```

#### New State Variables
```dart
bool _openToAllOffers = false;
bool _acceptTradeCoins = true;
bool _acceptTimeCredits = true;
List<File> _selectedImages = [];
final ImagePicker _picker = ImagePicker();
```

#### New Methods
```dart
Future<void> _pickImages() // Handle multiple image selection
void _removeImage(int index) // Remove specific image
double _getDurationHours(String duration) // Convert duration to hours
```

## Dependencies
- `image_picker: ^1.1.2` (already in pubspec.yaml)
- `dart:io` for File handling

## UI/UX Improvements
1. **Consistent Design Language**: All sections use white cards with subtle shadows
2. **Better Visual Hierarchy**: Clear section titles with proper spacing
3. **Improved Form Validation**: Required fields marked with asterisks
4. **Better User Guidance**: Helpful hints and placeholder text
5. **Responsive Grid**: Image grid adapts to screen size (4 columns)

## Future Enhancements (TODO)
1. **Image Upload to Supabase Storage**: Currently images are selected but not uploaded. Implement upload to `listing-images` bucket:
   ```dart
   // Upload to storage.buckets.get('listing-images')
   // Store URLs in images array
   ```

2. **Image Compression**: Optimize images before upload
3. **Reorder Images**: Allow drag-and-drop to reorder images
4. **Camera Integration**: Add option to take photos directly from camera
5. **Tags Autocomplete**: Suggest tags based on category

## Database Schema Reference
The `listings` table supports:
- `preferred_items` (text[]): Array of items the seller wants in exchange
- `tags` (text[]): Array of tags for better searchability
- `metadata` (JSONB): Flexible field for storing trade preferences

## Testing Checklist
- [ ] Test image picker on Android
- [ ] Test image picker on iOS
- [ ] Verify form validation
- [ ] Test tag parsing (comma-separated)
- [ ] Verify data is correctly saved to database
- [ ] Test with both Physical Items and Services
- [ ] Verify trade preferences are stored in metadata
- [ ] Test with different screen sizes

## Known Issues
- Images are not yet uploaded to Supabase Storage (implementation pending)
- Image picker may require platform-specific permissions setup in AndroidManifest.xml and Info.plist

## Sample Data
When creating a listing, the form generates data like:
```json
{
  "title": "Vintage Film Camera",
  "description": "Well-maintained Nikon F3 in excellent condition...",
  "category": "Electronics",
  "price": 25000,
  "location": "Lagos, Nigeria",
  "tags": ["vintage", "camera", "photography"],
  "preferred_items": ["Looking for vintage records, hiking equipment, or design books"],
  "metadata": {
    "open_to_all_offers": false,
    "accept_trade_coins": true,
    "accept_time_credits": true
  }
}
```

---

**Last Updated**: December 11, 2025
**Status**: ✅ Completed - Ready for Testing

