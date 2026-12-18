Bride Guide (Brides Marketplace)
A Flutter app that connects brides with wedding photographers and makeup artists in Egypt. Brides search by governorate, view a provider's packages, gallery and ratings, and book a day. Providers accept or reject requests, and accepted days are locked on their calendar.
Run
Windows: double-click run.bat (runs flutter pub get then flutter run -d chrome).
Or manually:
flutter pub get
flutter run -d chrome
Demo mode (no Firebase, in-memory sample data): flutter run -d chrome --dart-define=DEMO=true
Features
Accounts
Sign up as a bride or a provider, with email verification.
Strong password rules (length, upper/lower case, number, symbol) plus confirmation.
Google sign-in, which then asks for an Egyptian mobile number (01[0125] + 8 digits).
Remember me, Log out, and Delete account (asks for the password again, then removes the user's data).
For brides
Search providers by service and by any of Egypt's 27 governorates.
Provider page: packages, gallery (tap a photo to zoom 1–5x), star ratings and reviews.
Book a day on a calendar; booked and off days can't be chosen.
Track bookings (Pending / Confirmed / Rejected / Cancelled) and cancel.
Rate a provider after an accepted booking.
For providers
Profile with photo, packages and up to 9 gallery photos.
Accept or reject requests. Accepting locks the day and auto-rejects other pending requests for the same day.
Mark days off on the calendar.
Shared
Once a booking is confirmed, each side sees the other's number with Call and WhatsApp buttons.
All lists update live (Firestore streams).
Tech
Flutter / Dart, Riverpod, Firebase Auth, Cloud Firestore, table_calendar, image_picker, url_launcher, shared_preferences.
Project structure
lib/
  main.dart              app start, Firebase init, Remember-me restore
  models.dart            data classes (user, provider, package, booking)
  state.dart             Riverpod providers, booking logic, governorates
  firebase_repo.dart     all Firebase Auth and Firestore calls
  provider_repo.dart     provider profile data access
  calendar.dart          booking calendar with locked days
  gallery.dart           gallery grid and photo viewer (zoom)
  ratings_section.dart   stars and reviews
  account.dart           log out / delete account
  widgets.dart           shared widgets (image picker, contact buttons, ...)
  geocoding.dart         address lookup (OpenStreetMap)
  screens/               auth, bride, provider_shell, provider_flow,
                         location, providers_map, notifications
firestore.rules          security rules
run.bat                  one-click run on Windows
Database (Firestore)
users/{uid}: name, email, phone, role
providers/{uid}: public profile (service, city, photo, gallery)
packages/{id}
busy/{yyyy-MM-dd}: locked days (booked or off)
ratings/{brideUid}
bookings/{id}: bride, provider, day, package, status, phones
See SCHEMA.md for details and FIREBASE_SETUP.md for connecting a Firebase project.
Security rules (summary)
A booking can only be created if the day isn't in busy/.
Only the provider can accept, and accepting must create the busy/ day in the same write.
A bride can only cancel her own booking.
A rating requires an accepted or finished booking.
Limitations
Push notifications need the Firebase Blaze plan, so they are not included.
Photos are stored compressed as Base64 in Firestore (no Firebase Storage).