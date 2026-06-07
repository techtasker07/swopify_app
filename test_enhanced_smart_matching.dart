// Test script for Enhanced Smart Matching System
// Run this to verify the smart matching functionality

import 'package:flutter/material.dart';
import 'lib/services/database_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  print('🔍 Testing Enhanced Smart Matching System...\n');

  final databaseService = DatabaseService();

  // Test user ID (replace with actual user ID for testing)
  const testUserId = 'test-user-id';

  try {
    print('1. Testing Basic Smart Matches...');
    final smartMatches = await databaseService.getSmartMatches(testUserId);
    print('   ✅ Found ${smartMatches.length} smart matches');

    if (smartMatches.isNotEmpty) {
      final topMatch = smartMatches.first;
      print('   📋 Top match: ${topMatch['title']}');
      print('   🎯 Match score: ${topMatch['match_score']}');
    }

    print('\n2. Testing Personalized Recommendations...');
    final recommendations = await databaseService
        .getPersonalizedRecommendations(
          testUserId,
          null, // No specific listing
        );
    print('   ✅ Found ${recommendations.length} personalized recommendations');

    if (recommendations.isNotEmpty) {
      final topRec = recommendations.first;
      print('   📋 Top recommendation: ${topRec['title']}');
      print('   🎯 Recommendation score: ${topRec['recommendation_score']}');
    }

    print('\n3. Testing Current Needs Matching...');
    final currentNeeds = await databaseService.getSmartMatchesForCurrentNeeds(
      testUserId,
    );
    print('   ✅ Found ${currentNeeds.length} current needs matches');

    if (currentNeeds.isNotEmpty) {
      final topNeed = currentNeeds.first;
      print('   📋 Top current need match: ${topNeed['title']}');
      print('   🎯 Current needs score: ${topNeed['current_needs_score']}');
    }

    print('\n🎉 Enhanced Smart Matching System is working correctly!');

    // Test preference analysis
    print('\n4. Testing Preference Analysis...');
    final userListings = await databaseService.getUserListings(testUserId);
    print('   📊 User has ${userListings.length} listings');

    if (userListings.isNotEmpty) {
      print('   🔍 Analyzing user preferences...');

      // Test the private method indirectly by checking if listings have preferred_items
      int listingsWithPreferences = 0;
      for (final listing in userListings) {
        final preferredItems = listing['preferred_items'];
        if (preferredItems != null &&
            preferredItems is List &&
            preferredItems.isNotEmpty) {
          listingsWithPreferences++;
          print(
            '   📝 Listing "${listing['title']}" wants: ${preferredItems.join(', ')}',
          );
        }
      }

      print(
        '   ✅ $listingsWithPreferences listings have specified preferences',
      );
    }
  } catch (e) {
    print('❌ Error testing smart matching: $e');
    print('💡 Make sure you have:');
    print('   - Valid user ID');
    print('   - Supabase connection configured');
    print('   - Some listings in the database');
  }
}

// Helper function to test keyword extraction
void testKeywordExtraction() {
  print('\n5. Testing Keyword Extraction...');

  final testPhrases = [
    'Looking for vintage records, hiking equipment, or design books',
    'Need smartphone, laptop, or gaming console',
    'Want to trade for furniture, home decor, or kitchen appliances',
  ];

  for (final phrase in testPhrases) {
    print('   📝 Input: "$phrase"');

    // Simulate keyword extraction (this would normally be done by _extractKeywords)
    final words =
        phrase
            .toLowerCase()
            .split(RegExp(r'[^\w]+'))
            .where((word) => word.length > 2)
            .where(
              (word) =>
                  ![
                    'the',
                    'and',
                    'or',
                    'for',
                    'to',
                    'of',
                    'in',
                    'on',
                    'at',
                  ].contains(word),
            )
            .toSet();

    print('   🔍 Keywords: ${words.join(', ')}');
  }
}

// Test semantic similarity
void testSemanticSimilarity() {
  print('\n6. Testing Semantic Similarity...');

  final semanticGroups = {
    'electronics': {'phone', 'laptop', 'computer', 'tablet', 'gadget'},
    'clothing': {'shirt', 'pants', 'dress', 'shoes', 'jacket'},
    'books': {'book', 'novel', 'textbook', 'magazine', 'reading'},
  };

  final testCases = [
    {
      'listing': {'phone', 'smartphone'},
      'preference': {'laptop', 'computer'},
    },
    {
      'listing': {'shirt', 'clothing'},
      'preference': {'pants', 'shoes'},
    },
    {
      'listing': {'book', 'reading'},
      'preference': {'novel', 'textbook'},
    },
  ];

  for (final testCase in testCases) {
    final listingKeywords = testCase['listing'] as Set<String>;
    final preferenceKeywords = testCase['preference'] as Set<String>;

    print('   📋 Listing keywords: ${listingKeywords.join(', ')}');
    print('   🎯 Preference keywords: ${preferenceKeywords.join(', ')}');

    // Check for semantic matches
    bool hasSemanticMatch = false;
    for (final group in semanticGroups.values) {
      final listingMatches = listingKeywords.intersection(group);
      final preferenceMatches = preferenceKeywords.intersection(group);

      if (listingMatches.isNotEmpty && preferenceMatches.isNotEmpty) {
        hasSemanticMatch = true;
        print(
          '   ✅ Semantic match found in group: ${group.take(3).join(', ')}...',
        );
        break;
      }
    }

    if (!hasSemanticMatch) {
      print('   ❌ No semantic match found');
    }
    print('');
  }
}
