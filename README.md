# Brides Marketplace (Flutter)

## Run
1. `cd brides_marketplace`
2. `flutter create .`   (generates android/ios folders; keeps lib/ and pubspec.yaml)
3. `flutter pub get`
4. `flutter run`

iOS: add NSPhotoLibraryUsageDescription and NSCameraUsageDescription to ios/Runner/Info.plist.

## Demo mode
- Login accepts any valid email + password. OTP code is 1234.
- Data is in memory (lib/state.dart). Firebase init is attempted in main.dart but Auth/Firestore are not wired yet.
- Map is a drawn placeholder. Google/Apple sign-in show a message.
- Provider home is a placeholder (not in the design).

## Accounts (in memory)
- Sign up creates a real account (email, password, role). Log in checks it; wrong email/password shows an error.
- Accounts live in memory, so they are lost when the app restarts. Firebase Auth/Firestore replaces this next.
- Seeded photographers/makeup artists (Mohamed Ali, ...) are sample directory entries with no login, so their requests stay Pending.
- To test the whole loop: sign up a provider (add a package in Profile), sign out, sign up a bride, book that provider, sign out, log in as the provider and accept.

## Contact after a booking is confirmed
- The other side's number appears with Call and WhatsApp buttons (url_launcher). Numbers are validated as Egyptian mobiles (01[0125] + 8 digits) and converted to +20 when opening the apps.
