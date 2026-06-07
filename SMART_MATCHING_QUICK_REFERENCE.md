# Smart Matching Quick Reference Guide

## Overview
The enhanced smart matching system analyzes user preferences from the `preferred_items` column to provide intelligent, personalized recommendations.

## Quick Start

### 1. Basic Smart Matching
```dart
// Get general smart matches for a user
final matches = await databaseService.getSmartMatches(userId);

// Each match includes a 'match_score' field
for (final match in matches) {
  print('${match['title']} - Score: ${match['match_score']}');
}
```

### 2. Personalized Recommendations
```dart
// Get recommendations based on a specific listing
final recommendations = await databaseService.getPersonalizedRecommendations(
  userId, 
  basedOnListingId: 123, // Optional: base on specific listing
);

// Results include 'recommendation_score'
```

### 3. Current Needs Matching
```dart
// Get matches based on user's recent preferences
final currentMatches = await databaseService.getSmartMatchesForCurrentNeeds(userId);

// Results include 'current_needs_score'
```

## How It Works

### Preference Analysis
The system analyzes the `preferred_items` column from user listings:

```dart
// Example listing data
{
  'title': 'Vintage Camera',
  'preferred_items': [
    'Looking for vintage records, hiking equipment, or design books'
  ],
  'category': 'Electronics',
  'tags': ['vintage', 'camera', 'photography']
}
```

### Extracted Data
- **Full Phrases**: "looking for vintage records, hiking equipment, or design books"
- **Keywords**: ['vintage', 'records', 'hiking', 'equipment', 'design', 'books']
- **Categories**: ['Electronics']
- **Tags**: ['vintage', 'camera', 'photography']

### Scoring System

| Factor | Points | Description |
|--------|--------|-------------|
| Exact Phrase Match | 50+ | Direct match with preferred_items text |
| Keyword Match | 30+ | Individual keyword matches |
| Mutual Interest | 35-40 | Listing owner wants what user offers |
| Same State | 15 | Location proximity bonus |
| Same LGA | +15 | Additional local bonus |
| Category Match | 20+ | Category preference matching |
| Tag Match | 12+ | Tag-based matching |
| Semantic Match | 15+ | Related terms and synonyms |
| Quality Bonus | 2-8 | Images, description, tags |
| Recency Bonus | 2-10 | Recent listings prioritized |

## Database Schema

### Preferred Items Column
```sql
preferred_items TEXT[] DEFAULT '{}' -- Array of preference strings
```

### Example Data
```sql
INSERT INTO listings (title, preferred_items, category) VALUES 
('iPhone 12', ARRAY['Android phone', 'Samsung Galaxy', 'Google Pixel'], 'Electronics'),
('Hiking Boots', ARRAY['camping gear', 'outdoor equipment', 'backpack'], 'Sports');
```

## Best Practices

### 1. Encourage Detailed Preferences
```dart
// Good: Specific preferences
'preferred_items': [
  'Looking for vintage vinyl records, especially jazz and blues',
  'Need camping equipment like tents or sleeping bags',
  'Interested in design books or art supplies'
]

// Avoid: Vague preferences
'preferred_items': ['anything', 'whatever', 'open to offers']
```

### 2. Use Multiple Preference Types
```dart
// Combine different preference types
'preferred_items': [
  'MacBook Pro or gaming laptop',        // Specific items
  'Electronics',                         // Categories
  'vintage, retro, collectible'          // Descriptive terms
]
```

### 3. Regular Updates
```dart
// Update preferences based on user behavior
await databaseService.updateListing(listingId, {
  'preferred_items': updatedPreferences,
  'updated_at': DateTime.now().toIso8601String(),
});
```

## Performance Tips

### 1. Efficient Queries
- System automatically limits results (10-15 items)
- Uses proper database indexes
- Implements fallback mechanisms

### 2. Caching Strategy
```dart
// Cache user preferences for better performance
class PreferenceCache {
  static final Map<String, Map<String, dynamic>> _cache = {};
  
  static Map<String, dynamic>? getUserPreferences(String userId) {
    return _cache[userId];
  }
  
  static void setUserPreferences(String userId, Map<String, dynamic> prefs) {
    _cache[userId] = prefs;
  }
}
```

### 3. Background Processing
```dart
// Process smart matches in background
Future<void> precomputeSmartMatches(String userId) async {
  final matches = await databaseService.getSmartMatches(userId);
  // Cache or store results for faster access
}
```

## Debugging and Analytics

### 1. Analyze User Preferences
```sql
-- Use the provided SQL function
SELECT * FROM analyze_user_preferences('user-id-here');
```

### 2. Monitor Match Quality
```dart
// Track recommendation effectiveness
class MatchingAnalytics {
  static void trackRecommendationClick(String userId, int listingId, double score) {
    // Log interaction for analysis
  }
  
  static void trackTradeFromRecommendation(String userId, int listingId) {
    // Track successful trades from recommendations
  }
}
```

### 3. Test Different Scenarios
```dart
// Test with different user types
final newUserMatches = await databaseService.getSmartMatches(newUserId);
final activeUserMatches = await databaseService.getSmartMatches(activeUserId);

print('New user matches: ${newUserMatches.length}');
print('Active user matches: ${activeUserMatches.length}');
```

## Common Issues and Solutions

### 1. No Matches Found
**Problem**: User gets no smart matches
**Solutions**:
- Check if user has location set
- Verify preferred_items are not empty
- Ensure there are available listings in the area
- Fall back to category-based matching

### 2. Poor Match Quality
**Problem**: Recommendations are not relevant
**Solutions**:
- Encourage users to be more specific in preferred_items
- Implement user feedback system
- Adjust scoring weights based on user behavior

### 3. Performance Issues
**Problem**: Smart matching is slow
**Solutions**:
- Ensure database indexes are created
- Implement result caching
- Reduce query complexity for large datasets

## Integration Examples

### 1. Dashboard Widget
```dart
class SmartMatchesWidget extends StatefulWidget {
  final String userId;
  
  @override
  _SmartMatchesWidgetState createState() => _SmartMatchesWidgetState();
}

class _SmartMatchesWidgetState extends State<SmartMatchesWidget> {
  List<Map<String, dynamic>> matches = [];
  
  @override
  void initState() {
    super.initState();
    _loadMatches();
  }
  
  Future<void> _loadMatches() async {
    final smartMatches = await DatabaseService().getSmartMatches(widget.userId);
    setState(() => matches = smartMatches);
  }
  
  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: matches.length,
      itemBuilder: (context, index) {
        final match = matches[index];
        return ListTile(
          title: Text(match['title']),
          subtitle: Text('Match Score: ${match['match_score'].toStringAsFixed(1)}'),
          onTap: () => _viewListing(match['id']),
        );
      },
    );
  }
}
```

### 2. Recommendation API
```dart
class RecommendationService {
  static Future<List<Map<String, dynamic>>> getRecommendations({
    required String userId,
    String type = 'smart', // 'smart', 'personalized', 'current'
    int? basedOnListingId,
  }) async {
    final db = DatabaseService();
    
    switch (type) {
      case 'personalized':
        return db.getPersonalizedRecommendations(userId, basedOnListingId);
      case 'current':
        return db.getSmartMatchesForCurrentNeeds(userId);
      default:
        return db.getSmartMatches(userId);
    }
  }
}
```

## Migration and Setup

### 1. Run Migration
```bash
# Apply the enhanced smart matching migration
psql -d your_database -f enhanced_smart_matching_migration.sql
```

### 2. Verify Setup
```sql
-- Check if indexes were created
SELECT indexname FROM pg_indexes WHERE tablename = 'listings';

-- Test the analysis function
SELECT * FROM analyze_user_preferences('test-user-id');
```

### 3. Update Application
```dart
// Ensure your app uses the new methods
final matches = await databaseService.getSmartMatches(userId);
// Replace old matching logic with new enhanced system
```

This enhanced smart matching system provides a powerful, flexible foundation for intelligent item recommendations that will improve user engagement and trading success rates.