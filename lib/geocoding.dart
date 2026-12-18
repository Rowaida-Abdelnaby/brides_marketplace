import 'dart:convert';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'models.dart';

/// Reverse geocoding: coordinates -> readable address + city.
/// Uses OpenStreetMap Nominatim (free, no API key, works on web and mobile).
/// Fair-use limit is about 1 request/second, fine for tapping a map.
/// Returns null when the lookup fails (no internet, timeout, nothing found).
Future<PlaceLocation?> reverseGeocode(LatLng p) async {
  final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
    'format': 'jsonv2',
    'lat': p.latitude.toString(),
    'lon': p.longitude.toString(),
    'zoom': '18',
    'addressdetails': '1',
    'accept-language': 'en',
  });
  try {
    final res = await http
        .get(uri, headers: {'User-Agent': 'BridesMarketplace/1.0'})
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) return null;
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    if (json['error'] != null) return null;
    final a = (json['address'] as Map?)?.cast<String, dynamic>() ?? {};

    String pick(List<String> keys) {
      for (final k in keys) {
        final v = a[k];
        if (v is String && v.trim().isNotEmpty) return v.trim();
      }
      return '';
    }

    final city = pick(['city', 'town', 'village', 'state', 'county'])
        .replaceAll(' Governorate', '');
    final road = pick(['road', 'pedestrian', 'neighbourhood']);
    final street = [pick(['house_number']), road]
        .where((s) => s.isNotEmpty)
        .join(' ');
    final district = pick(['suburb', 'quarter', 'neighbourhood']);

    final parts = <String>[];
    for (final s in [street, district, city]) {
      if (s.isNotEmpty && !parts.contains(s)) parts.add(s);
    }
    final address = parts.isNotEmpty
        ? parts.join(', ')
        : ((json['display_name'] as String?) ?? '');
    if (address.isEmpty) return null;

    return PlaceLocation(
      address: address,
      city: city,
      latitude: p.latitude,
      longitude: p.longitude,
    );
  } catch (_) {
    return null;
  }
}
