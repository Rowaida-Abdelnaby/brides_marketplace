import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'models.dart';

/// Talks to Firebase (Auth + Cloud Firestore) and converts between the
/// database documents (see SCHEMA.md) and the app models in models.dart.
///
/// Collections:
///   users/{uid}                    name, email, role, phone, createdAt (+ address, weddingDate, ...)
///   providers/{uid}                userId, name, category, city, bio, photoUrl, rating, phone, lat, lng
///   providers/{uid}/packages/{id}  title, price, description (+ hours, pictures, album)
///   bookings/{id}                  brideId, providerId, packageId, packageTitle, price, date,
///                                  status, createdAt (+ time, bride contact, package details)
///
/// Fields marked (+) are extra fields the app screens need. They are stored in
/// the same documents; the security rules allow them.
class FirebaseRepo {
  FirebaseRepo._();

  static FirebaseAuth get _auth => FirebaseAuth.instance;
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static String? get uid => _auth.currentUser?.uid;
  static Stream<String?> uidChanges() =>
      _auth.authStateChanges().map((u) => u?.uid);

  // ============================ value mapping ============================

  /// App ServiceType <-> database `category` ('makeup' | 'photography').
  static String categoryOf(ServiceType s) =>
      s == ServiceType.photographer ? 'photography' : 'makeup';
  static ServiceType serviceOf(dynamic c) =>
      (c == 'photography' || c == 'photographer')
          ? ServiceType.photographer
          : ServiceType.makeup;

  /// App BookingStatus <-> database `status`. "confirmed" is stored as
  /// 'accepted' (as in SCHEMA.md); finished / cancelled are stored by name.
  static String statusToDb(BookingStatus s) =>
      s == BookingStatus.confirmed ? 'accepted' : s.name;
  static BookingStatus statusFromDb(dynamic s) {
    if (s == 'accepted' || s == 'confirmed') return BookingStatus.confirmed;
    return BookingStatus.values.firstWhere((v) => v.name == s,
        orElse: () => BookingStatus.pending);
  }

  /// Photos are saved as small `data:` URIs (or http URLs). Local file paths
  /// mean nothing on another device, so they are not saved.
  static String? _photo(dynamic v) =>
      (v is String && (v.startsWith('data:') || v.startsWith('http'))) ? v : null;

  static double? _num(dynamic v) =>
      v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
  static DateTime? _date(dynamic v) =>
      v is Timestamp ? v.toDate() : (v is DateTime ? v : null);

  // ================================ auth =================================

  /// Creates the Firebase Auth account and sends the verification email.
  /// Returns null on success or an error message.
  ///
  /// If the email belongs to an account that was never verified (sign-up was
  /// left half way) and the password matches, that account is reused.
  static Future<String?> createAuthAccount(String email, String password) async {
    final e0 = email.trim();
    try {
      // Went back from the verify screen and changed the email: drop the
      // unverified account that was just made.
      final cur = _auth.currentUser;
      if (cur != null && !cur.emailVerified) {
        if (cur.email?.toLowerCase() == e0.toLowerCase()) {
          await sendVerificationEmail();
          return null;
        }
        await cur.delete();
      }
      await _auth.createUserWithEmailAndPassword(email: e0, password: password);
    } on FirebaseAuthException catch (e) {
      if (e.code != 'email-already-in-use') return _authMessage(e);
      try {
        final cred = await _auth.signInWithEmailAndPassword(email: e0, password: password);
        if (cred.user?.emailVerified ?? false) {
          await _auth.signOut();
          return _authMessage(e); // already registered -> log in instead
        }
      } catch (_) {
        return _authMessage(e);
      }
    } catch (e) {
      return 'Something went wrong: $e';
    }
    await sendVerificationEmail();
    return null;
  }

  /// True when the signed-in user has opened the link in the verification email.
  static bool get emailVerified => _auth.currentUser?.emailVerified ?? false;

  /// Sends (or re-sends) the verification email. Returns null or an error message.
  static Future<String?> sendVerificationEmail() async {
    try {
      await _auth.currentUser?.sendEmailVerification();
      return null;
    } on FirebaseAuthException catch (e) {
      return _authMessage(e);
    } catch (e) {
      return 'Something went wrong: $e';
    }
  }

  /// Reloads the user from Firebase and returns whether the email is verified.
  static Future<bool> checkEmailVerified() async {
    final u = _auth.currentUser;
    if (u == null) return false;
    await u.reload();
    return _auth.currentUser?.emailVerified ?? false;
  }

  /// Returns null on success or an error message.
  static Future<String?> logIn(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(
          email: email.trim(), password: password);
      return null;
    } on FirebaseAuthException catch (e) {
      return _authMessage(e);
    } catch (e) {
      return 'Something went wrong: $e';
    }
  }

  static Future<void> signOut() => _auth.signOut();

  /// Google sign-in (popup on the web, Google's sign-in page on phones).
  /// Returns (error, isNew): isNew is true when users/{uid} does not exist yet,
  /// so the app still has to ask for the role and the details.
  static Future<(String?, bool)> signInWithGoogle() async {
    try {
      final g = GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'});
      final cred = kIsWeb ? await _auth.signInWithPopup(g) : await _auth.signInWithProvider(g);
      final user = cred.user;
      if (user == null) return ('Google sign-in was cancelled.', false);
      final doc = await _db.collection('users').doc(user.uid).get();
      return (null, !doc.exists);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' || e.code == 'cancelled-popup-request' || e.code == 'web-context-canceled') {
        return ('Google sign-in was cancelled.', false);
      }
      if (e.code == 'popup-blocked') {
        return ('The browser blocked the Google window. Allow pop-ups for this site and try again.', false);
      }
      if (e.code == 'account-exists-with-different-credential') {
        return ('This email already has an account. Log in with your email and password.', false);
      }
      return (_authMessage(e), false);
    } catch (e) {
      return ('Something went wrong: $e', false);
    }
  }

  /// True when the signed-in user logs in with Google (not a password).
  static bool get usesGoogle =>
      _auth.currentUser?.providerData.any((p) => p.providerId == 'google.com') == true &&
      _auth.currentUser?.providerData.any((p) => p.providerId == 'password') != true;

  /// Firebase asks for a fresh log in before an account can be deleted.
  /// [password] for email accounts; Google accounts get the Google window.
  static Future<String?> reauthenticate(String? password) async {
    final u = _auth.currentUser;
    if (u == null) return 'Not logged in';
    try {
      if (usesGoogle) {
        final g = GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'});
        kIsWeb ? await u.reauthenticateWithPopup(g) : await u.reauthenticateWithProvider(g);
      } else {
        await u.reauthenticateWithCredential(
            EmailAuthProvider.credential(email: u.email ?? '', password: password ?? ''));
      }
      return null;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-mismatch') return 'Choose the same Google account you are logged in with.';
      if (e.code == 'popup-closed-by-user' || e.code == 'web-context-canceled') return 'Cancelled.';
      return _authMessage(e);
    } catch (e) {
      return 'Something went wrong: $e';
    }
  }

  /// Deletes the signed-in user's data and then the login itself:
  /// provider page (packages, calendar days, ratings) and users/{uid}.
  /// Bookings stay (the other side keeps its history) but must already be
  /// cancelled by the caller.
  static Future<void> deleteAccountData({required bool isProvider}) async {
    final me = uid;
    if (me == null) throw StateError('Not logged in');
    if (isProvider) {
      final prov = _db.collection('providers').doc(me);
      for (final sub in ['packages', 'busy', 'ratings']) {
        final docs = await prov.collection(sub).get();
        for (final d in docs.docs) {
          await d.reference.delete();
        }
      }
      await prov.delete();
    }
    await _db.collection('users').doc(me).delete();
    await _auth.currentUser?.delete();
  }

  /// Name and email of the signed-in Firebase user (for a new Google account).
  static (String, String) get currentNameEmail {
    final u = _auth.currentUser;
    return (u?.displayName ?? '', u?.email ?? '');
  }

  /// Sends Firebase's password-reset email. Returns null or an error message.
  static Future<String?> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
      return null;
    } on FirebaseAuthException catch (e) {
      return _authMessage(e);
    } catch (e) {
      return 'Something went wrong: $e';
    }
  }

  static String _authMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'This email is already registered. Please log in.';
      case 'invalid-email':
        return 'Enter a valid email';
      case 'weak-password':
        return 'Password is too weak (at least 6 characters).';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Wrong email or password. New here? Sign up first.';
      case 'network-request-failed':
        return 'No internet connection.';
      case 'operation-not-allowed':
        return 'Email/Password sign-in is not enabled in Firebase Authentication.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a few minutes and try again.';
      default:
        return 'Something went wrong (${e.code}).';
    }
  }

  // ================================ users ================================

  /// Loads users/{uid} of the signed-in user. If the document is missing
  /// (sign-up was not finished), a basic bride profile is created.
  static Future<UserProfile> loadProfile() async {
    final user = _auth.currentUser!;
    final ref = _db.collection('users').doc(user.uid);
    final doc = await ref.get();
    final m = doc.data();
    if (m == null) {
      final p = UserProfile(
          email: user.email ?? '', name: (user.email ?? '').split('@').first);
      await saveUser(p, create: true);
      return p;
    }
    final role = m['role'] == 'provider' ? Role.provider : Role.bride;
    final lat = _num(m['lat']), lng = _num(m['lng']);
    return UserProfile(
      name: '${m['name'] ?? ''}',
      email: '${m['email'] ?? user.email ?? ''}',
      phone: '${m['phone'] ?? ''}',
      role: role,
      address: '${m['address'] ?? ''}',
      weddingDate: _date(m['weddingDate']),
      weddingLocation: '${m['weddingLocation'] ?? ''}',
      providerId: role == Role.provider ? user.uid : null,
      avatarPath: _photo(m['photo']),
      location: (lat != null && lng != null)
          ? PlaceLocation(
              address: '${m['address'] ?? ''}',
              city: '${m['city'] ?? ''}',
              latitude: lat,
              longitude: lng)
          : null,
    );
  }

  /// Writes users/{uid} for the signed-in user.
  static Future<void> saveUser(UserProfile p, {bool create = false}) async {
    final id = uid;
    if (id == null) return;
    await _db.collection('users').doc(id).set({
      'name': p.name,
      'email': p.email,
      'role': p.role == Role.provider ? 'provider' : 'bride',
      'phone': p.phone.isEmpty ? null : p.phone,
      'address': p.address,
      'weddingLocation': p.weddingLocation,
      'photo': _photo(p.avatarPath),
      'weddingDate':
          p.weddingDate == null ? null : Timestamp.fromDate(p.weddingDate!),
      if (p.location != null) ...{
        'city': p.location!.city,
        'lat': p.location!.latitude,
        'lng': p.location!.longitude,
      },
      if (create) 'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ============================== providers ==============================

  static ProviderInfo providerFromMap(
      String id, Map<String, dynamic> m, List<ServicePackage> packages) {
    return ProviderInfo(
      id: id,
      name: '${m['name'] ?? ''}',
      service: serviceOf(m['category'] ?? m['service']),
      city: '${m['city'] ?? ''}',
      address: '${m['address'] ?? m['city'] ?? ''}',
      years: (_num(m['years']) ?? 0).toInt(),
      rating: _num(m['rating']) ?? 0,
      ratingCount: (_num(m['ratingCount']) ?? 0).toInt(),
      bio: '${m['bio'] ?? ''}',
      phone: '${m['phone'] ?? ''}',
      facebook: '${m['facebook'] ?? ''}',
      instagram: '${m['instagram'] ?? ''}',
      featured: (_num(m['featured']) ?? 0).toInt(),
      available: m['available'] != false,
      latitude: _num(m['lat'] ?? m['latitude']),
      longitude: _num(m['lng'] ?? m['longitude']),
      avatarPath: _photo(m['photoUrl']),
      works: [
        for (final w in (m['works'] is List ? m['works'] as List : const []))
          if (_photo(w) != null) '$w'
      ],
      packages: packages,
    );
  }

  /// packages/{id}. Seeded packages only have a description such as
  /// "4 hours, 200 edited photos, album", so hours/pictures/album are read from it.
  static ServicePackage packageFromMap(String id, Map<String, dynamic> m) {
    final desc = '${m['description'] ?? ''}';
    int? fromDesc(String pattern) {
      final x = RegExp(pattern, caseSensitive: false).firstMatch(desc);
      return x == null ? null : int.tryParse(x.group(1)!);
    }

    return ServicePackage(
      id: id,
      name: '${m['title'] ?? m['name'] ?? 'Package'}',
      price: (_num(m['price']) ?? 0).toInt(),
      hours: (_num(m['hours']) ?? fromDesc(r'(\d+)\s*hours?') ?? 0).toInt(),
      pictures: (_num(m['pictures']) ??
              fromDesc(r'(\d+)\s*(?:edited\s*)?(?:photos|pictures)') ??
              0)
          .toInt(),
      album: m['album'] == true ||
          (m['album'] == null && desc.toLowerCase().contains('album')),
      description: desc,
    );
  }

  /// Live list of all providers with their packages subcollection.
  static Stream<List<ProviderInfo>> watchProviders() {
    late final StreamController<List<ProviderInfo>> out;
    StreamSubscription? top;
    final docs = <String, Map<String, dynamic>>{};
    final pkgs = <String, List<ServicePackage>>{};
    final subs = <String, StreamSubscription>{};
    final rates = <String, (double, int)>{}; // average stars, count
    final rsubs = <String, StreamSubscription>{};
    final busy = <String, Map<String, String>>{}; // day -> 'booked' | 'off'
    final bsubs = <String, StreamSubscription>{};

    void emit() {
      if (out.isClosed) return;
      out.add([
        for (final e in docs.entries)
          () {
            final p = providerFromMap(e.key, e.value, pkgs[e.key] ?? const []);
            final r = rates[e.key];
            final b = busy[e.key] ?? const {};
            return p.copyWith(
              rating: (r != null && r.$2 > 0) ? r.$1 : null,
              ratingCount: (r != null && r.$2 > 0) ? r.$2 : null,
              bookedDays: {for (final x in b.entries) if (x.value == 'booked') x.key},
              offDays: {for (final x in b.entries) if (x.value == 'off') x.key},
            );
          }(),
      ]);
    }

    out = StreamController<List<ProviderInfo>>(
      onListen: () {
        top = _db.collection('providers').snapshots().listen((snap) {
          docs
            ..clear()
            ..addAll({for (final d in snap.docs) d.id: d.data()});
          for (final id in subs.keys.toList()) {
            if (!docs.containsKey(id)) {
              subs.remove(id)!.cancel();
              rsubs.remove(id)?.cancel();
              bsubs.remove(id)?.cancel();
              pkgs.remove(id);
              rates.remove(id);
              busy.remove(id);
            }
          }
          for (final id in docs.keys) {
            subs[id] ??= _packages(id).snapshots().listen((ps) {
              pkgs[id] = ps.docs.map((d) => packageFromMap(d.id, d.data())).toList()
                ..sort((a, b) => a.price.compareTo(b.price));
              emit();
            }, onError: (_) {});
            rsubs[id] ??= _ratings(id).snapshots().listen((rs) {
              final stars = [
                for (final d in rs.docs)
                  if ((_num(d.data()['stars']) ?? 0) > 0) _num(d.data()['stars'])!
              ];
              rates[id] = stars.isEmpty
                  ? (0.0, 0)
                  : (stars.reduce((a, b) => a + b) / stars.length, stars.length);
              emit();
            }, onError: (_) {});
            bsubs[id] ??= _busy(id).snapshots().listen((bs) {
              busy[id] = {
                for (final d in bs.docs) d.id: d.data()['reason'] == 'off' ? 'off' : 'booked'
              };
              emit();
            }, onError: (_) {});
          }
          emit();
        }, onError: out.addError);
      },
      onCancel: () async {
        await top?.cancel();
        for (final s in [...subs.values, ...rsubs.values, ...bsubs.values]) {
          await s.cancel();
        }
        subs.clear();
        rsubs.clear();
        bsubs.clear();
        await out.close();
      },
    );
    return out.stream;
  }

  /// providers/{id}/busy/{yyyy-MM-dd}: days nobody can book.
  /// reason 'booked' (with bookingId) or 'off' (closed by the provider).
  static CollectionReference<Map<String, dynamic>> _busy(String providerId) =>
      _db.collection('providers').doc(providerId).collection('busy');

  /// The signed-in provider closes or reopens a day by hand.
  static Future<void> setDayOff(DateTime day, bool off) {
    final me = uid;
    if (me == null) throw StateError('Not logged in');
    final ref = _busy(me).doc(dayKey(day));
    return off
        ? ref.set({'reason': 'off', 'bookingId': null, 'createdAt': FieldValue.serverTimestamp()})
        : ref.delete();
  }

  static CollectionReference<Map<String, dynamic>> _ratings(String providerId) =>
      _db.collection('providers').doc(providerId).collection('ratings');

  /// Saves the signed-in bride's rating (1-5) for a provider she booked.
  static Future<void> rateProvider(
      String providerId, String bookingId, int stars, String brideName) {
    final me = uid;
    if (me == null) throw StateError('Not logged in');
    return _ratings(providerId).doc(me).set({
      'stars': stars,
      'bookingId': bookingId,
      'brideName': brideName,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// All ratings of one provider, newest first.
  static Stream<List<Rating>> watchRatings(String providerId) =>
      _ratings(providerId).snapshots().map((s) {
        final list = [
          for (final d in s.docs)
            Rating(
              brideName: '${d.data()['brideName'] ?? 'Bride'}',
              stars: ((d.data()['stars'] as num?) ?? 0).toInt().clamp(1, 5),
              date: _date(d.data()['createdAt']),
            )
        ];
        list.sort((a, b) => (b.date ?? DateTime(2000)).compareTo(a.date ?? DateTime(2000)));
        return list;
      });

  static CollectionReference<Map<String, dynamic>> _packages(String providerId) =>
      _db.collection('providers').doc(providerId).collection('packages');

  /// Writes providers/{id} and syncs its packages subcollection.
  /// [old] is the previous version, used to delete removed packages.
  static Future<void> saveProvider(ProviderInfo p,
      {ProviderInfo? old, bool create = false}) async {
    final ref = _db.collection('providers').doc(p.id);
    final batch = _db.batch();
    batch.set(
        ref,
        {
          'userId': p.id,
          'name': p.name,
          'category': categoryOf(p.service),
          'city': p.city,
          'address': p.address,
          'bio': p.bio,
          'rating': p.rating,
          'ratingCount': p.ratingCount,
          'phone': p.phone.isEmpty ? null : p.phone,
          'lat': p.latitude,
          'lng': p.longitude,
          'years': p.years,
          'available': p.available,
          'featured': p.featured,
          'facebook': p.facebook,
          'instagram': p.instagram,
          'photoUrl': _photo(p.avatarPath),
          'works': [for (final w in p.works) if (_photo(w) != null) w],
          if (create) 'createdAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true));

    final keep = <String>{};
    for (final k in p.packages) {
      final doc = k.id.isEmpty ? _packages(p.id).doc() : _packages(p.id).doc(k.id);
      keep.add(doc.id);
      batch.set(doc, {
        'title': k.name,
        'price': k.price,
        'description': k.description.isNotEmpty ? k.description : k.summary(p.service),
        'hours': k.hours,
        'pictures': k.pictures,
        'album': k.album,
      });
    }
    for (final k in old?.packages ?? const <ServicePackage>[]) {
      if (k.id.isNotEmpty && !keep.contains(k.id)) {
        batch.delete(_packages(p.id).doc(k.id));
      }
    }
    await batch.commit();
  }

  // =============================== bookings ==============================

  /// Bookings of the signed-in user: as bride (brideId) or provider (providerId).
  static Stream<List<Map<String, dynamic>>> watchBookings(String uid, Role role) =>
      _db
          .collection('bookings')
          .where(role == Role.provider ? 'providerId' : 'brideId', isEqualTo: uid)
          .snapshots()
          .map((s) => s.docs.map((d) => {'id': d.id, ...d.data()}).toList());

  static Future<void> createBooking(ProviderInfo p, ServicePackage pkg,
      DateTime date, String time, UserProfile bride) {
    final brideId = uid;
    if (brideId == null) throw StateError('Not logged in');
    return _db.collection('bookings').add({
      'brideId': brideId,
      'providerId': p.id,
      'packageId': pkg.id,
      'packageTitle': pkg.name,
      'price': pkg.price,
      'date': Timestamp.fromDate(date),
      'day': dayKey(date), // the rules refuse it if providers/{id}/busy/{day} exists
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      // extra fields shown on the booking cards
      'time': time,
      'hours': pkg.hours,
      'pictures': pkg.pictures,
      'album': pkg.album,
      'providerName': p.name,
      'providerCategory': categoryOf(p.service),
      'providerPhone': p.phone,
      'brideName': bride.name,
      'brideEmail': bride.email,
      'bridePhone': bride.phone,
      'brideAddress': bride.address,
    });
  }

  /// Changes a booking's status and keeps the provider's calendar in step:
  ///  - accepted  -> the day is locked (providers/{id}/busy/{day}); fails if
  ///                 the day is already taken.
  ///  - cancelled after it was accepted -> the day is opened again.
  static Future<void> setBookingStatus(Booking b, BookingStatus s) async {
    final ref = _db.collection('bookings').doc(b.id);
    final busyRef = _busy(b.provider.id).doc(dayKey(b.date));
    final batch = _db.batch();
    batch.update(ref, {'status': statusToDb(s)});
    if (s == BookingStatus.confirmed) {
      batch.set(busyRef, {
        'reason': 'booked',
        'bookingId': b.id,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else if (s == BookingStatus.cancelled && b.status == BookingStatus.confirmed) {
      batch.delete(busyRef);
    }
    await batch.commit();
  }

  static Booking bookingFromMap(
      Map<String, dynamic> m, List<ProviderInfo> providers) {
    final providerId = '${m['providerId'] ?? ''}';
    final found = providers.where((p) => p.id == providerId);
    final provider = found.isNotEmpty
        ? found.first
        : ProviderInfo(
            id: providerId,
            name: '${m['providerName'] ?? ''}',
            service: serviceOf(m['providerCategory']),
            city: '',
            years: 0,
            rating: 0,
            bio: '',
            packages: const [],
            phone: '${m['providerPhone'] ?? ''}',
          );
    return Booking(
      id: '${m['id']}',
      provider: provider,
      package: ServicePackage(
        id: '${m['packageId'] ?? ''}',
        name: '${m['packageTitle'] ?? ''}',
        price: (_num(m['price']) ?? 0).toInt(),
        hours: (_num(m['hours']) ?? 0).toInt(),
        pictures: (_num(m['pictures']) ?? 0).toInt(),
        album: m['album'] == true,
      ),
      brideName: '${m['brideName'] ?? ''}',
      brideEmail: '${m['brideEmail'] ?? ''}',
      bridePhone: '${m['bridePhone'] ?? ''}',
      brideAddress: '${m['brideAddress'] ?? ''}',
      date: _date(m['date']) ?? DateTime.now(),
      time: '${m['time'] ?? ''}',
      status: statusFromDb(m['status']),
    );
  }
}
