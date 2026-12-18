# ربط التطبيق بـ Firebase

التطبيق متوصّل بالداتابيز (Firestore + Authentication) في الكود.
فاضل خطوة واحدة على جهازك علشان يتوصل بمشروع Firebase نفسه:

## 1) توليد ملف الإعدادات (مرة واحدة)
افتحي terminal جوه فولدر `brides_marketplace` واكتبي:

    flutter create .
    dart pub global activate flutterfire_cli
    firebase login
    flutterfire configure --project=brides-marketplace-6e1cd
    flutter pub get

- `flutter create .` بيعمل فولدرات android / ios (مش بيمسح lib).
- `flutterfire configure` هيسألك على المنصات (اختاري android و web) وهيكتب
  `lib/firebase_options.dart` الحقيقي مكان الملف المؤقت.
- لو `firebase` مش موجود: `npm install -g firebase-tools`.

## 2) قواعد الحماية (Rules)
ملف `firestore.rules` اتعدّل عشان العروسة تقدر تلغي حجزها (status = cancelled).
لازم يتنشر، من Console -> Firestore -> Rules (الصقي الملف واعملي Publish) أو:

    firebase deploy --only firestore:rules,firestore:indexes

## 3) تشغيل

    flutter run

لو ملف `firebase_options.dart` لسه مؤقت، التطبيق بيشتغل في Demo mode (داتا في الذاكرة)
وبيكتب في الـ console: `Firebase not connected, running in demo mode`.

## إيه اللي بيتحفظ فين
| في التطبيق | في Firestore |
|---|---|
| Sign up / Log in | Firebase Auth (Email/Password) + `users/{uid}`؛ لازم تأكيد الإيميل باللينك قبل الدخول |
| مقدم خدمة جديد / تعديل البروفايل والباكدجات | `providers/{uid}` + `providers/{uid}/packages` |
| الحجز | `bookings` (status: pending / accepted / rejected / finished / cancelled) |
| قبول / رفض / إنهاء من الـ provider | `bookings/{id}.status` |

- Makeup = `makeup`، Photographer = `photography` (زي SCHEMA.md).
- Confirmed في التطبيق = `accepted` في الداتابيز.
- فيه حقول زيادة بتتحفظ مع الحقول الأساسية (زي time و brideName و years و address)
  لأن الشاشات محتاجاها.

## إضافات
- الباسورد لازم يكون 8 حروف على الأقل وفيه حرف كبير وصغير ورقم ورمز، وفيه خانة تأكيد.
- Forgot password بيبعت لينك تغيير الباسورد على الإيميل.
- Remember me: لو متعلّم، التطبيق بيفتح على طول على الصفحة الرئيسية المرة الجاية.
- الصور (صورة البروفايل وصور الشغل) بتتصغّر وتتحفظ في Firestore نفسه، فبتظهر على أي جهاز.
- التقييم بيتحفظ في `providers/{id}/ratings/{brideUid}`، والـ rules مش بتسمح بالتقييم غير لعروسة عندها حجز مقبول أو خلص مع المقدم ده.
- الإشعارات بقت من الحجوزات الحقيقية (طلب جديد، قبول، رفض، إلغاء، تذكير، تقييم).

## حاجات لسه ناقصة
- صورة البطاقة (ID) اللي بيرفعها مقدم الخدمة مش بتتحفظ، لأنها بيانات حساسة ومكانها الصح Firebase Storage (محتاج خطة Blaze).
- العروسة مش بتشوف حجوزات الناس التانية، فالفلترة بـ "اليوم متاح ولا لأ" بتعتمد على حجوزاتها هي بس.
- Google / Apple sign-in لسه رسالة بس.
- كود SMS على الموبايل محتاج خطة Blaze.
- اختياري: من Authentication -> Settings -> Password policy ممكن تفرضي نفس شروط الباسورد من ناحية Firebase كمان (عشان صفحة Reset password بتاعة Firebase).
