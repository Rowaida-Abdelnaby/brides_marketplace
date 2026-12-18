enum Role { bride, provider }

/// One bride's star rating of a provider (providers/{id}/ratings/{brideUid}).
class Rating {
  const Rating({required this.brideName, required this.stars, this.date});
  final String brideName;
  final int stars;
  final DateTime? date;
}

/// Calendar day key used in Firestore, e.g. "2026-12-22".
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

enum ServiceType {
  makeup,
  photographer;

  String get label => this == makeup ? 'Makeup artist' : 'Photographer';
  List<String> get tags => this == photographer
      ? ['Wedding photo section', 'Wedding photographer']
      : ['Bridal makeup section', 'Bridal makeup artist'];
}

enum BookingStatus { pending, confirmed, rejected, finished, cancelled }

class PlaceLocation {
  const PlaceLocation({
    required this.address,
    required this.city,
    required this.latitude,
    required this.longitude,
  });

  final String address;
  final String city;
  final double latitude;
  final double longitude;
}

class UserProfile {
  const UserProfile({
    this.location,
    this.name = '',
    this.email = '',
    this.phone = '',
    this.role = Role.bride,
    this.address = '',
    this.weddingDate,
    this.weddingLocation = '',
    this.avatarPath,
    this.providerId,
  });

  final PlaceLocation? location;
  final String name, email, phone, address, weddingLocation;
  final Role role;
  final DateTime? weddingDate;
  final String? avatarPath;
  final String? providerId;

  UserProfile copyWith({
    PlaceLocation? location,
    String? name,
    String? email,
    String? phone,
    Role? role,
    String? address,
    DateTime? weddingDate,
    String? weddingLocation,
    String? avatarPath,
    String? providerId,
  }) =>
      UserProfile(
        location: location ?? this.location,
        name: name ?? this.name,
        email: email ?? this.email,
        phone: phone ?? this.phone,
        role: role ?? this.role,
        address: address ?? this.address,
        weddingDate: weddingDate ?? this.weddingDate,
        weddingLocation: weddingLocation ?? this.weddingLocation,
        avatarPath: avatarPath ?? this.avatarPath,
        providerId: providerId ?? this.providerId,
      );
}

class ServicePackage {
  const ServicePackage({
    this.id = '',
    required this.name,
    required this.hours,
    required this.pictures,
    required this.album,
    required this.price,
    this.description = '',
  });

  /// Firestore document id in providers/{uid}/packages (empty until saved).
  final String id;
  final String description;
  final String name;
  final int hours, pictures, price;
  final bool album;

  String summary(ServiceType s) => s == ServiceType.photographer
      ? '$hours hours · $pictures pictures${album ? ' · Album' : ''}'
      : '$hours hours';
}

class ProviderInfo {
  const ProviderInfo({
    required this.id,
    required this.name,
    required this.service,
    required this.city,
    required this.years,
    required this.rating,
    required this.bio,
    required this.packages,
    this.address = '',
    this.facebook = '',
    this.instagram = '',
    this.works = const [],
    this.featured = 0,
    this.available = true,
    this.avatarPath,
    this.phone = '',
    this.ratingCount = 12,
    this.latitude,
    this.longitude,
    this.bookedDays = const {},
    this.offDays = const {},
  });

  /// Builds a provider from a Firestore document (id + fields).
  /// Expected fields: name, service ("makeup" | "photographer"), city, address,
  /// years, rating, latitude, longitude (numbers). Missing fields get defaults.
  factory ProviderInfo.fromMap(String id, Map<String, dynamic> m) {
    double? num_(dynamic v) =>
        v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
    final pk = <ServicePackage>[];
    final rawPk = m['packages'];
    if (rawPk is List) {
      for (final e in rawPk) {
        if (e is Map) {
          pk.add(ServicePackage(
            name: '${e['name'] ?? 'Package'}',
            hours: (num_(e['hours']) ?? 0).toInt(),
            pictures: (num_(e['pictures']) ?? 0).toInt(),
            album: e['album'] == true,
            price: (num_(e['price']) ?? 0).toInt(),
          ));
        }
      }
    }
    return ProviderInfo(
      id: id,
      name: '${m['name'] ?? ''}',
      service: ServiceType.values.firstWhere(
          (s) => s.name == m['service'],
          orElse: () => ServiceType.makeup),
      city: '${m['city'] ?? ''}',
      address: '${m['address'] ?? ''}',
      years: (num_(m['years']) ?? 0).toInt(),
      rating: num_(m['rating']) ?? 0,
      ratingCount: (num_(m['ratingCount']) ?? 0).toInt(),
      bio: '${m['bio'] ?? ''}',
      phone: '${m['phone'] ?? ''}',
      available: m['available'] != false,
      packages: pk,
      latitude: num_(m['latitude']),
      longitude: num_(m['longitude']),
    );
  }

  final String id, name, city, bio, address, facebook, instagram, phone;
  final ServiceType service;
  final int years, featured, ratingCount;
  final double rating;
  final List<ServicePackage> packages;
  final List<String> works;
  final bool available;
  final String? avatarPath;

  /// Saved map position (null until the provider has one).
  final double? latitude, longitude;

  /// Days (dayKey) taken by an accepted booking, and days the provider closed
  /// by hand. Brides cannot book either.
  final Set<String> bookedDays, offDays;
  bool isBooked(DateTime d) => bookedDays.contains(dayKey(d));
  bool isOff(DateTime d) => offDays.contains(dayKey(d));
  bool isBusy(DateTime d) => isBooked(d) || isOff(d);
  bool get hasLocation => latitude != null && longitude != null;

  /// Lowest package price, shown as "From ... EGP" in search results.
  int get price => packages.isEmpty
      ? 0
      : packages.map((p) => p.price).reduce((a, b) => a < b ? a : b);

  ProviderInfo copyWith({
    String? name,
    ServiceType? service,
    String? city,
    String? address,
    int? years,
    int? featured,
    String? facebook,
    String? instagram,
    List<ServicePackage>? packages,
    List<String>? works,
    bool? available,
    String? avatarPath,
    String? phone,
    double? rating,
    int? ratingCount,
    double? latitude,
    double? longitude,
    Set<String>? bookedDays,
    Set<String>? offDays,
  }) =>
      ProviderInfo(
        id: id,
        name: name ?? this.name,
        service: service ?? this.service,
        city: city ?? this.city,
        years: years ?? this.years,
        rating: rating ?? this.rating,
        ratingCount: ratingCount ?? this.ratingCount,
        phone: phone ?? this.phone,
        bio: bio,
        packages: packages ?? this.packages,
        address: address ?? this.address,
        facebook: facebook ?? this.facebook,
        instagram: instagram ?? this.instagram,
        works: works ?? this.works,
        featured: featured ?? this.featured,
        available: available ?? this.available,
        avatarPath: avatarPath ?? this.avatarPath,
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
        bookedDays: bookedDays ?? this.bookedDays,
        offDays: offDays ?? this.offDays,
      );
}

class Booking {
  const Booking({
    required this.id,
    required this.provider,
    required this.package,
    required this.brideName,
    required this.brideAddress,
    required this.date,
    required this.time,
    required this.status,
    required this.brideEmail,
    this.bridePhone = '',
  });
  final String id, time, brideName, brideAddress, brideEmail, bridePhone;
  final ProviderInfo provider;
  final ServicePackage package;
  final DateTime date;
  final BookingStatus status;

  bool get isActive =>
      status == BookingStatus.pending || status == BookingStatus.confirmed;

  Booking copyWith({BookingStatus? status}) => Booking(
        id: id,
        provider: provider,
        package: package,
        brideName: brideName,
        brideAddress: brideAddress,
        date: date,
        time: time,
        status: status ?? this.status,
        brideEmail: brideEmail,
        bridePhone: bridePhone,
      );
}
