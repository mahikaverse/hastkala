import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

class CapturedLocation {
  final double? latitude;
  final double? longitude;
  final String locality;
  final String subLocality;
  final String? pincode;
  final String city;
  final String state;
  final String displayAddress;
  final bool permissionDenied;
  final bool serviceDisabled;
  final String? error;

  const CapturedLocation({
    this.latitude,
    this.longitude,
    this.locality = '',
    this.subLocality = '',
    this.pincode,
    this.city = '',
    this.state = '',
    this.displayAddress = '',
    this.permissionDenied = false,
    this.serviceDisabled = false,
    this.error,
  });

  bool get hasCoordinates => latitude != null && longitude != null;
  bool get hasError => error != null && error!.isNotEmpty;

  String get formattedLocalityAndPin {
    final loc = locality.isNotEmpty
        ? locality
        : (subLocality.isNotEmpty ? subLocality : city);
    final pinText = (pincode != null && pincode!.trim().isNotEmpty)
        ? 'PIN ${pincode!.trim()}'
        : 'PIN code unavailable';
    if (loc.isNotEmpty) return '$loc • $pinText';
    return pinText;
  }
}

class CircularLocationService {
  CircularLocationService({
    Future<bool> Function()? isServiceEnabled,
    Future<LocationPermission> Function()? checkPermission,
    Future<LocationPermission> Function()? requestPermission,
    Future<Position> Function()? getCurrentPosition,
    Future<List<Placemark>> Function(double lat, double lng)? reverseGeocode,
  })  : _isServiceEnabled = isServiceEnabled ?? Geolocator.isLocationServiceEnabled,
        _checkPermission = checkPermission ?? Geolocator.checkPermission,
        _requestPermission = requestPermission ?? Geolocator.requestPermission,
        _getCurrentPosition = getCurrentPosition ?? _defaultGetPosition,
        _reverseGeocode = reverseGeocode ?? _defaultReverseGeocode;

  static Future<List<Placemark>> _defaultReverseGeocode(double lat, double lng) {
    return Geocoding().placemarkFromCoordinates(lat, lng);
  }

  final Future<bool> Function() _isServiceEnabled;
  final Future<LocationPermission> Function() _checkPermission;
  final Future<LocationPermission> Function() _requestPermission;
  final Future<Position> Function() _getCurrentPosition;
  final Future<List<Placemark>> Function(double lat, double lng) _reverseGeocode;

  static Future<Position> _defaultGetPosition() {
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );
  }

  /// One-time high-accuracy foreground GPS capture + reverse geocoding.
  Future<CapturedLocation> captureCurrentLocation() async {
    try {
      final enabled = await _isServiceEnabled();
      if (!enabled) {
        return const CapturedLocation(
          serviceDisabled: true,
          error: 'Location services (GPS) are turned off. Please enable GPS or enter your locality manually.',
        );
      }

      var permission = await _checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await _requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const CapturedLocation(
          permissionDenied: true,
          error: 'Location permission denied. You can allow permission or enter your locality manually.',
        );
      }

      final pos = await _getCurrentPosition();
      String locality = '';
      String subLocality = '';
      String? pincode;
      String city = '';
      String state = '';

      try {
        final placemarks = await _reverseGeocode(pos.latitude, pos.longitude);
        if (placemarks.isNotEmpty) {
          final p = placemarks.first;
          subLocality = (p.subLocality ?? '').trim();
          locality = (p.locality ?? '').trim();
          if (locality.isEmpty) {
            locality = (p.subAdministrativeArea ?? '').trim();
          }
          city = (p.locality ?? p.subAdministrativeArea ?? '').trim();
          state = (p.administrativeArea ?? '').trim();
          final rawPin = (p.postalCode ?? '').trim();
          pincode = rawPin.isNotEmpty ? rawPin : null;
        }
      } catch (_) {
        // Coordinates were captured even if reverse geocoding failed.
      }

      final parts = <String>[
        if (subLocality.isNotEmpty) subLocality,
        if (locality.isNotEmpty && locality != subLocality) locality,
        if (city.isNotEmpty && city != locality) city,
        if (state.isNotEmpty) state,
        if (pincode != null && pincode.isNotEmpty) pincode,
      ];

      return CapturedLocation(
        latitude: pos.latitude,
        longitude: pos.longitude,
        locality: locality.isNotEmpty ? locality : subLocality,
        subLocality: subLocality,
        pincode: pincode,
        city: city,
        state: state,
        displayAddress: parts.join(', '),
      );
    } catch (_) {
      return const CapturedLocation(
        error: 'Could not detect GPS location. Please retry or enter your locality manually.',
      );
    }
  }
}
