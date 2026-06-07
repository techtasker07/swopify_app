import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class LocationService {
  Future<bool> requestPermission() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return false;
    }

    return true;
  }

  Future<Position?> getCurrentPosition() async {
    try {
      final hasPermission = await requestPermission();
      if (!hasPermission) {
        return null;
      }

      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
    } catch (e) {
      print('Error getting current position: $e');
      return null;
    }
  }

  Future<String?> getStateFromCoordinates(double latitude, double longitude) async {
    try {
      final apiKey = dotenv.env['GOOGLE_MAPS_API_KEY'];
      if (apiKey == null || apiKey.isEmpty) {
        print('Google Maps API key not found');
        return null;
      }

      final url = 'https://maps.googleapis.com/maps/api/geocode/json?latlng=$latitude,$longitude&key=$apiKey';
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'OK' && data['results'].isNotEmpty) {
          final result = data['results'][0];
          final addressComponents = result['address_components'] as List;

          // Find the administrative area level 1 (state/province)
          for (var component in addressComponents) {
            final types = component['types'] as List;
            if (types.contains('administrative_area_level_1')) {
              return component['long_name'];
            }
          }
        }
      } else {
        print('Geocoding API error: ${response.statusCode}');
      }
    } catch (e) {
      print('Error getting state from coordinates: $e');
    }
    return null;
  }

  Future<String?> getCurrentState() async {
    final position = await getCurrentPosition();
    if (position != null) {
      return await getStateFromCoordinates(position.latitude, position.longitude);
    }
    return null;
  }
}