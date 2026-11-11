import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

class LocationResult {
  final String areaName;
  final bool isCovered;
  final double latitude;
  final double longitude;

  LocationResult({
    required this.areaName,
    required this.isCovered,
    required this.latitude,
    required this.longitude,
  });
}

class LocationService {
  /// Covered areas kasama ang Meycauayan at Bulacan
  static const List<String> coveredAreas = [
    // Bulacan
    'Meycauayan',
    'Bulacan',
    'Marilao',
    'Obando',
    'Bocaue',
    'San Jose del Monte',
    'Malolos',

    // Metro Manila / Kalapit na Lungsod
    'Valenzuela',
    'Caloocan',
    'Malabon',
    'Navotas',
    'Quezon City',
    'Manila',

    // Emulator Default (Mountain View / California)
    'Mountain View',
    'California',
  ];

  static Future<LocationResult> getAreaDetails() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return Future.error('Location services are disabled.');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return Future.error('Location permissions are denied.');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return Future.error('Location permissions are permanently denied.');
    }

    final Position position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );

    String detectedName = 'Unknown Location';
    bool isCovered = false;

    try {
      // Paggamit ng Geocoding instance (bago sa geocoding 5.0+)
      final Geocoding geocoding = Geocoding();
      final List<Placemark> placemarks = await geocoding.placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty) {
        final Placemark place = placemarks.first;
        final String locality = place.locality ?? '';
        final String subAdminArea = place.subAdministrativeArea ?? '';
        final String adminArea = place.administrativeArea ?? '';

        detectedName = locality.isNotEmpty
            ? locality
            : (subAdminArea.isNotEmpty ? subAdminArea : adminArea);

        if (detectedName.isEmpty) {
          detectedName = 'Detected Location';
        }

        isCovered = coveredAreas.any(
          (area) =>
              locality.toLowerCase().contains(area.toLowerCase()) ||
              subAdminArea.toLowerCase().contains(area.toLowerCase()) ||
              adminArea.toLowerCase().contains(area.toLowerCase()),
        );
      }
    } catch (_) {
      detectedName =
          'Lat: ${position.latitude.toStringAsFixed(2)}, Lon: ${position.longitude.toStringAsFixed(2)}';
    }

    return LocationResult(
      areaName: detectedName,
      isCovered: isCovered,
      latitude: position.latitude,
      longitude: position.longitude,
    );
  }
}