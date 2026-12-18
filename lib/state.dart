import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'firebase_repo.dart';
import 'main.dart' show firebaseReady;
import 'models.dart';

/// Two modes:
///  - Firebase connected (firebaseReady): accounts are Firebase Auth users,
///    providers / packages / bookings / users are read from and written to
///    Cloud Firestore (see firebase_repo.dart and SCHEMA.md).
///  - Demo mode (Firebase not configured): everything lives in memory.
const demoOtp = '1234';
/// Egypt's 27 governorates, shown in the city dropdowns.
const cities = [
  'Cairo', 'Giza', 'Alexandria', 'Qalyubia', 'Gharbia', 'Dakahlia',
  'Sharqia', 'Monufia', 'Beheira', 'Kafr El Sheikh', 'Damietta',
  'Port Said', 'Ismailia', 'Suez', 'Faiyum', 'Beni Suef', 'Minya',
  'Asyut', 'Sohag', 'Qena', 'Luxor', 'Aswan', 'Red Sea', 'New Valley',
  'Matrouh', 'North Sinai', 'South Sinai',
];

/// Old city names saved before the governorate list, mapped to their
/// governorate so search still finds those providers.
const _oldCities = {'Tanta': 'Gharbia', 'Mansoura': 'Dakahlia'};
String governorateOf(String city) => _oldCities[city] ?? city;

List<ServicePackage> _pkgs(int base) => [
      ServicePackage(name: 'Main package', hours: 3, pictures: 50, album: false, price: base),
      ServicePackage(name: 'Full package', hours: 6, pictures: 150, album: true, price: base + 500),
    ];

final seedProviders = <ProviderInfo>[
  ProviderInfo(id: 'p1', latitude: 30.7865, longitude: 31.0004, phone: '01000000001', name: 'Mohamed Ali', service: ServiceType.photographer, city: 'Gharbia', address: 'Tanta, Mohamed Saeed St', years: 5, rating: 4.8, bio: 'Wedding photographer focused on natural, candid moments.', packages: _pkgs(1500), facebook: 'facebook.com/mohamedali', instagram: '@mohamedali.photo'),
  ProviderInfo(id: 'p2', latitude: 31.2327, longitude: 29.9486, phone: '01000000002', name: 'Omar Hassan', service: ServiceType.photographer, city: 'Alexandria', address: 'Alexandria, Stanley', years: 8, rating: 4.9, bio: 'Cinematic photo and video coverage for the whole day.', packages: _pkgs(2500), instagram: '@omar.frames'),
  ProviderInfo(id: 'p3', latitude: 30.0626, longitude: 31.33, phone: '01000000003', name: 'Youssef Adel', service: ServiceType.photographer, city: 'Cairo', address: 'Cairo, Nasr City', years: 3, rating: 4.5, bio: 'Affordable packages with fast delivery of edited photos.', packages: _pkgs(1200)),
  ProviderInfo(id: 'p4', latitude: 30.7897, longitude: 30.9985, phone: '01000000004', name: 'Nada Hassan', service: ServiceType.makeup, city: 'Gharbia', address: 'Tanta, El Geish St', years: 6, rating: 4.9, bio: 'Soft glam and bridal looks that last all night.', packages: _pkgs(2000), instagram: '@nada.makeup'),
  ProviderInfo(id: 'p5', latitude: 31.2156, longitude: 29.9437, phone: '01000000005', name: 'Salma Ibrahim', service: ServiceType.makeup, city: 'Alexandria', address: 'Alexandria, Smouha', years: 9, rating: 4.7, bio: 'Full bridal makeup and hair with a trial session.', packages: _pkgs(3000)),
  ProviderInfo(id: 'p6', latitude: 29.9602, longitude: 31.2569, phone: '01000000006', name: 'Mariam Khaled', service: ServiceType.makeup, city: 'Cairo', address: 'Cairo, Maadi', years: 4, rating: 4.6, bio: 'Natural makeup for brides who want to look like themselves.', packages: _pkgs(1800)),
];

/// Uid of the signed-in Firebase user (null when signed out or in demo mode).
final authUidProvider = StreamProvider<String?>((ref) {
  if (!firebaseReady) return Stream.value(null);
  return FirebaseRepo.uidChanges();
});

/// Live providers + packages from Firestore (rules need a signed-in user).
final _remoteProvidersProvider = StreamProvider<List<ProviderInfo>>((ref) {
  final uid = ref.watch(authUidProvider).valueOrNull;
  if (!firebaseReady || uid == null) return Stream.value(const []);
  return FirebaseRepo.watchProviders();
});

class ProvidersNotifier extends Notifier<List<ProviderInfo>> {
  @override
  List<ProviderInfo> build() {
    if (!firebaseReady) return seedProviders;
    return ref.watch(_remoteProvidersProvider).valueOrNull ?? const [];
  }

  /// Adds a provider. With Firebase this creates providers/{uid}.
  Future<void> add(ProviderInfo p) async {
    state = [...state, p];
    if (!firebaseReady) return;
    await FirebaseRepo.saveProvider(p, create: true);
  }

  /// The signed-in provider closes / reopens a day on their calendar.
  Future<String?> setDayOff(String providerId, DateTime day, bool off) async {
    final k = dayKey(day);
    state = [
      for (final p in state)
        if (p.id == providerId)
          p.copyWith(offDays: off ? {...p.offDays, k} : ({...p.offDays}..remove(k)))
        else
          p
    ];
    if (!firebaseReady) return null;
    try {
      await FirebaseRepo.setDayOff(day, off);
      return null;
    } catch (e) {
      return 'Could not update your calendar: $e';
    }
  }

  /// A bride rates a provider after a confirmed / finished booking.
  /// Returns null on success or an error message.
  Future<String?> rate(Booking b, int stars, String brideName) async {
    if (!firebaseReady) {
      update(b.provider.id, (p) => p.copyWith(
          rating: (p.rating * p.ratingCount + stars) / (p.ratingCount + 1),
          ratingCount: p.ratingCount + 1));
      return null;
    }
    try {
      await FirebaseRepo.rateProvider(b.provider.id, b.id, stars, brideName);
      return null;
    } catch (e) {
      return 'Could not save your rating: $e';
    }
  }

  /// Like [update], but waits for Firestore and returns an error message
  /// (the change is undone if saving failed).
  Future<String?> save(String id, ProviderInfo Function(ProviderInfo) f) async {
    final before = state;
    ProviderInfo? old;
    ProviderInfo? updated;
    state = [
      for (final p in state)
        if (p.id == id) (updated = f(old = p)) else p
    ];
    if (!firebaseReady || updated == null || id != FirebaseRepo.uid) return null;
    try {
      await FirebaseRepo.saveProvider(updated, old: old);
      return null;
    } catch (e) {
      state = before;
      return '$e'.contains('exceeds') || '$e'.contains('too large')
          ? 'Too many photos. Delete one and try again.'
          : 'Could not save: $e';
    }
  }

  /// Updates a provider. With Firebase only the signed-in provider's own
  /// document is saved (the security rules allow nothing else).
  void update(String id, ProviderInfo Function(ProviderInfo) f) {
    ProviderInfo? old;
    ProviderInfo? updated;
    state = [
      for (final p in state)
        if (p.id == id) (updated = f(old = p)) else p
    ];
    if (!firebaseReady || updated == null) return;
    if (id == FirebaseRepo.uid) {
      FirebaseRepo.saveProvider(updated, old: old)
          .catchError((e) => debugPrint('Saving provider failed: $e'));
    }
  }
}

final providersProvider = NotifierProvider<ProvidersNotifier, List<ProviderInfo>>(ProvidersNotifier.new);

/// Id of the signed-in provider (empty when a bride is signed in).
final ownerIdProvider = Provider<String>((ref) => ref.watch(sessionProvider).providerId ?? '');

final ownerProvider = Provider<ProviderInfo>((ref) {
  final id = ref.watch(ownerIdProvider);
  return ref.watch(providersProvider).firstWhere(
        (p) => p.id == id,
        orElse: () => const ProviderInfo(id: '', name: '', service: ServiceType.photographer, city: '', years: 0, rating: 0, bio: '', packages: []),
      );
});

class SessionNotifier extends Notifier<UserProfile> {
  /// True once users/{uid} exists (after log in or finished sign-up), so
  /// profile edits are saved to Firestore.
  bool _saved = false;

  @override
  UserProfile build() => const UserProfile();

  /// Updates the signed-in profile and keeps the saved account in sync.
  void update(UserProfile Function(UserProfile) f) {
    state = f(state);
    ref.read(accountsProvider.notifier).sync(state);
    if (firebaseReady && _saved) {
      FirebaseRepo.saveUser(state)
          .catchError((e) => debugPrint('Saving profile failed: $e'));
    }
  }

  /// Like [update], but waits for Firestore and returns an error message.
  Future<String?> save(UserProfile Function(UserProfile) f) async {
    final before = state;
    state = f(state);
    ref.read(accountsProvider.notifier).sync(state);
    if (!firebaseReady || !_saved) return null;
    try {
      await FirebaseRepo.saveUser(state);
      return null;
    } catch (e) {
      state = before;
      return 'Could not save: $e';
    }
  }

  void signIn(UserProfile p) {
    state = p;
    _saved = true;
  }

  /// Creates users/{uid} at the end of sign-up (Firebase), or the in-memory
  /// account (demo mode).
  Future<void> finishSignUp() async {
    if (firebaseReady) {
      await FirebaseRepo.saveUser(state, create: true);
      _saved = true;
    } else {
      ref.read(accountsProvider.notifier).create(ref.read(draftPasswordProvider), state);
    }
  }

  void reset() {
    state = const UserProfile();
    _saved = false;
    if (firebaseReady) unawaited(FirebaseRepo.signOut());
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, UserProfile>(SessionNotifier.new);

/// In-memory accounts. Replace with Firebase Auth + Firestore users.
class Account {
  const Account({required this.password, required this.profile});
  final String password;
  final UserProfile profile;
}

String emailKey(String e) => e.trim().toLowerCase();

class AccountsNotifier extends Notifier<Map<String, Account>> {
  @override
  Map<String, Account> build() => {};

  bool exists(String email) => state.containsKey(emailKey(email));

  void remove(String email) => state = {...state}..remove(emailKey(email));

  void create(String password, UserProfile profile) =>
      state = {...state, emailKey(profile.email): Account(password: password, profile: profile)};

  void sync(UserProfile profile) {
    final k = emailKey(profile.email);
    final a = state[k];
    if (a == null) return;
    state = {...state, k: Account(password: a.password, profile: profile)};
  }

  /// Returns the profile when email and password match, otherwise null.
  UserProfile? login(String email, String password) {
    final a = state[emailKey(email)];
    if (a == null || a.password != password) return null;
    return a.profile;
  }
}

final accountsProvider = NotifierProvider<AccountsNotifier, Map<String, Account>>(AccountsNotifier.new);

/// Password typed on the sign-up screen, kept until onboarding finishes.
class DraftPasswordNotifier extends Notifier<String> {
  @override
  String build() => '';
  void set(String v) => state = v;
}

final draftPasswordProvider = NotifierProvider<DraftPasswordNotifier, String>(DraftPasswordNotifier.new);

/// Booking documents of the signed-in user (as bride or as provider).
final _bookingDocsProvider = StreamProvider<List<Map<String, dynamic>>>((ref) {
  final uid = ref.watch(authUidProvider).valueOrNull;
  final role = ref.watch(sessionProvider.select((s) => s.role));
  if (!firebaseReady || uid == null) return Stream.value(const []);
  return FirebaseRepo.watchBookings(uid, role);
});

class BookingsNotifier extends Notifier<List<Booking>> {
  @override
  List<Booking> build() {
    if (!firebaseReady) return [];
    final docs = ref.watch(_bookingDocsProvider).valueOrNull ?? const [];
    final providers = ref.watch(providersProvider);
    return [for (final m in docs) FirebaseRepo.bookingFromMap(m, providers)];
  }

  /// Returns null on success or an error message.
  Future<String?> add(ProviderInfo p, ServicePackage pkg, DateTime date, String time, UserProfile bride) async {
    final latest = ref.read(providersProvider).where((x) => x.id == p.id).firstOrNull ?? p;
    if (latest.isBusy(date)) {
      return '${p.name} is not available on ${dayKey(date)}. Please choose another day.';
    }
    if (firebaseReady) {
      try {
        await FirebaseRepo.createBooking(p, pkg, date, time, bride);
        return null;
      } catch (e) {
        return '$e'.contains('permission')
            ? '${p.name} is not available on ${dayKey(date)}. Please choose another day.'
            : 'Could not send the booking: $e';
      }
    }
    state = [
      ...state,
      Booking(
        id: 'b${DateTime.now().microsecondsSinceEpoch}',
        provider: p,
        package: pkg,
        brideName: bride.name,
        brideAddress: bride.address,
        brideEmail: bride.email,
        bridePhone: bride.phone,
        date: date,
        time: time,
        status: BookingStatus.pending,
      ),
    ];
    return null;
  }

  /// Returns null on success or an error message.
  Future<String?> setStatus(String id, BookingStatus s) async {
    final before = state;
    final b = before.where((x) => x.id == id).firstOrNull;
    if (b == null) return 'Booking not found';
    // Accepting a day that is already taken (another accepted booking or a
    // day off) is refused.
    if (s == BookingStatus.confirmed) {
      final taken = before.any((x) =>
          x.id != id &&
          x.provider.id == b.provider.id &&
          x.status == BookingStatus.confirmed &&
          dayKey(x.date) == dayKey(b.date));
      final owner = ref.read(providersProvider).where((p) => p.id == b.provider.id).firstOrNull;
      if (taken || (owner?.isBusy(b.date) ?? false)) {
        return 'You already have a booking (or a day off) on ${dayKey(b.date)}.';
      }
    }
    state = [for (final x in state) if (x.id == id) x.copyWith(status: s) else x];
    if (firebaseReady) {
      try {
        await FirebaseRepo.setBookingStatus(b, s);
      } catch (e) {
        state = before;
        return (s == BookingStatus.confirmed && '$e'.contains('permission'))
            ? 'This day is already booked.'
            : 'Could not update the booking: $e';
      }
    }
    // The day is now taken: decline the other requests for the same day.
    if (s == BookingStatus.confirmed) {
      final others = state.where((x) =>
          x.id != id &&
          x.provider.id == b.provider.id &&
          x.status == BookingStatus.pending &&
          dayKey(x.date) == dayKey(b.date)).toList();
      for (final o in others) {
        await setStatus(o.id, BookingStatus.rejected);
      }
    }
    return null;
  }

  Future<String?> cancel(String id) => setStatus(id, BookingStatus.cancelled);
}

final bookingsProvider = NotifierProvider<BookingsNotifier, List<Booking>>(BookingsNotifier.new);

/// Star ratings of one provider (empty in demo mode).
final ratingsProvider = StreamProvider.family<List<Rating>, String>((ref, providerId) {
  if (!firebaseReady || providerId.isEmpty) return Stream.value(const <Rating>[]);
  return FirebaseRepo.watchRatings(providerId);
});

final myBookingsProvider = Provider<List<Booking>>((ref) {
  final email = emailKey(ref.watch(sessionProvider).email);
  return ref.watch(bookingsProvider).where((b) => emailKey(b.brideEmail) == email).toList();
});

final ownerBookingsProvider = Provider<List<Booking>>((ref) {
  final id = ref.watch(ownerIdProvider);
  return ref.watch(bookingsProvider).where((b) => b.provider.id == id).toList();
});

Booking? activeBookingFor(List<Booking> all, ServiceType s) {
  for (final b in all) {
    if (b.provider.service == s && b.isActive) return b;
  }
  return null;
}

class TabNotifier extends Notifier<int> {
  @override
  int build() => 0;
  void set(int i) => state = i;
}

final tabProvider = NotifierProvider<TabNotifier, int>(TabNotifier.new);
final providerTabProvider = NotifierProvider<TabNotifier, int>(TabNotifier.new);

class SearchQuery {
  const SearchQuery({this.service = ServiceType.makeup, this.date, this.city, this.minPrice, this.maxPrice});
  final ServiceType service;
  final DateTime? date;
  final String? city;
  final int? minPrice, maxPrice;
}

class SearchNotifier extends Notifier<SearchQuery> {
  @override
  SearchQuery build() => const SearchQuery();
  void set(SearchQuery q) => state = q;
  void setService(ServiceType s) => state = SearchQuery(
      service: s, date: state.date, city: state.city, minPrice: state.minPrice, maxPrice: state.maxPrice);
}

final searchProvider = NotifierProvider<SearchNotifier, SearchQuery>(SearchNotifier.new);

final resultsProvider = Provider<List<ProviderInfo>>((ref) {
  final q = ref.watch(searchProvider);
  final bookings = ref.watch(bookingsProvider);
  final providers = ref.watch(providersProvider);
  return providers.where((p) {
    if (p.service != q.service || !p.available || p.packages.isEmpty) return false;
    if (q.city != null && governorateOf(p.city) != q.city) return false;
    final inRange = p.packages.any((k) =>
        (q.minPrice == null || k.price >= q.minPrice!) && (q.maxPrice == null || k.price <= q.maxPrice!));
    if (!inRange) return false;
    if (q.date != null) {
      final d = q.date!;
      if (p.isBusy(d)) return false;
      final taken = bookings.any((b) =>
          b.provider.id == p.id &&
          b.isActive &&
          b.date.year == d.year && b.date.month == d.month && b.date.day == d.day);
      if (taken) return false;
    }
    return true;
  }).toList();
});

/// Provider-side onboarding uploads: keys are 'avatar', 'works'.
class UploadsNotifier extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() => {};
  void put(String k, String path) => state = {...state, k: path};
  void remove(String k) => state = {...state}..remove(k);
  void clear() => state = {};
}

final uploadsProvider = NotifierProvider<UploadsNotifier, Map<String, String>>(UploadsNotifier.new);

const manualItems = ['Venue', 'Wedding dress', 'Music'];

class ManualNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => <String>{};
  void toggle(String k) => state = state.contains(k) ? ({...state}..remove(k)) : {...state, k};
}

final manualProvider = NotifierProvider<ManualNotifier, Set<String>>(ManualNotifier.new);
