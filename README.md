<div dir="rtl">

# أجدابيا بلاي · AjdabiyaPlay

شبكة اجتماعية كروية وحجز ملاعب: تطبيق Flutter، وخادم Django، وقاعدة بيانات PostgreSQL.

الشرح الكامل للخطة والأكواد في [`docs/GUIDE.md`](docs/GUIDE.md)، وما تم وما بقي في [`PROJECT_STATUS.md`](PROJECT_STATUS.md).

## ما تحتاجه مرة واحدة

| البرنامج | ملاحظة |
|---|---|
| [Flutter 3.47](https://docs.flutter.dev/get-started/install) أو أحدث | ومعه Chrome، أو هاتف، أو محاكي Android |
| [Python 3.11](https://www.python.org/downloads/) أو أحدث | على Windows علّم الخيار **Add python.exe to PATH** أثناء التثبيت |
| VS Code مع إضافة Flutter | يقترح التثبيت وحده عند فتح المجلد |

لا تحتاج إلى تثبيت PostgreSQL. نسخة صغيرة منه تأتي مع حزم الخادم وتعمل وحدها.

## التشغيل

1. فك الضغط في مسار قصير بحروف إنجليزية، مثل `C:\ajdabiya_play`.
2. افتح المجلد كاملاً في VS Code.
3. اضغط **F5** واختر **AjdabiyaPlay (server + Chrome)**.
4. أول مرة تُنزَّل الحزم وتُبنى القاعدة، فانتظر حتى يظهر في الأسفل: `AjdabiyaPlay server is ready`.
5. من شاشة الدخول اختر «حساباً تجريبياً»، أو أنشئ حسابك. رمز التحقق أثناء التجربة: `123456`.

إن لم يعمل زر F5: شغّل `start_server.bat` بنقرتين (أو ‎`./start_server.sh` على Mac وLinux)، ثم من مجلد `app`:

</div>

```
flutter pub get
flutter run -d chrome
```

<div dir="rtl">

| ما تريده | العنوان أو الأمر |
|---|---|
| لوحة الإدارة | <http://127.0.0.1:8000/admin/>‎ · الاسم `admin` · كلمة المرور `Play@2026` |
| قائمة العناوين التفاعلية | <http://127.0.0.1:8000/api/docs/>‎ |
| تشغيل بلا بيانات تجريبية | `start_server.bat --empty` |
| البدء من جديد | أوقف الخادم واحذف المجلد `backend/.data` |
| اختبارات الخادم | من مجلد `backend`: ‎`.venv\Scripts\python -m pytest` |
| اختبارات التطبيق | من مجلد `app`: ‎`flutter test` |

## على هاتف حقيقي

ضع الهاتف والحاسوب على شبكة Wi-Fi نفسها. يكتب الخادم عند تشغيله سطراً مثل `On a phone (same Wi-Fi) http://192.168.1.5:8000`. من شاشة الدخول اضغط «عنوان الخادم» واكتب هذا العنوان. إن سألك Windows عن جدار الحماية فاسمح لـ Python بالشبكة الخاصة.

محاكي Android يجد الخادم وحده.

## ملف APK لهاتف Android

| أين تبنيه | ما تفعله |
|---|---|
| على حاسوبك | ثبّت [Android Studio](https://developer.android.com/studio) وافتحه مرة واحدة، ثم شغّل `build_apk.bat` بنقرتين. يظهر `AjdabiyaPlay.apk` في مجلد المشروع |
| على GitHub | ارفع المشروع إلى مستودع خاص، فيبني GitHub الملف وحده مع كل تعديل ويجرّبه على هاتف افتراضي. تجده في صفحة المستودع تحت **Releases** |

أرسل الملف إلى الهاتف وافتحه، واسمح بالتثبيت من هذا المصدر عندما يسألك Android. عند أول تشغيل اضغط «عنوان الخادم» واكتب العنوان كما في الفقرة السابقة.

هذه نسخة للتجربة. عندما يصبح لك خادم على الإنترنت، ابنِ نسخة مربوطة به: `build_apk.bat https://api.example.ly`

## مشاكل معروفة وحلولها

| ما تراه | الحل |
|---|---|
| `Python was not found` | ثبّت Python من الموقع الرسمي مع خيار PATH، ثم أعد فتح VS Code |
| الخادم لا يبدأ والمسار فيه حروف عربية أو مسافات | انقل المشروع إلى مسار مثل `C:\ajdabiya_play` |
| `Port 8000 is already in use by another program` | برنامج آخر يستعمل المنفذ. أغلقه، أو شغّل `start_server.bat --port 8001` واكتب العنوان الجديد في «عنوان الخادم» |
| قاعدة البيانات المدمجة لا تعمل على جهازك | ثبّت PostgreSQL 16، ثم اكتب في `backend/.env`: ‎`DATABASE_URL=postgres://postgres:PASSWORD@localhost:5432/ajdabiyaplay` |
| `No Android SDK found` عند بناء APK | ثبّت Android Studio وافتحه مرة، ثم نفّذ `flutter doctor --android-licenses` |
| بناء نسخة Windows يطلب `atlstr.h` | أضف مكوّن **C++ ATL** من مثبّت Visual Studio. نسخة المتصفح لا تحتاجه |

## المجلدات

</div>

```
app/                 Flutter app        (lib/features, lib/state, lib/core …)
backend/             Django server      (accounts, bookings, wallet, matches …)
docs/                GUIDE.md: the plan and the code explained · API.md: every address
start_server.*       starts the server and its database on this computer
build_apk.*          makes AjdabiyaPlay.apk for Android phones
.github/             lets GitHub build and try the APK by itself
docker-compose.yml   a complete live server
```

---

## English, in short

Open this folder in VS Code and press F5 → **AjdabiyaPlay (server + Chrome)**. The first start creates `backend/.venv`, installs the packages, starts a private PostgreSQL and fills it with sample data. Sample accounts are offered on the sign-in screen; the one-time code while developing is `123456`. Admin site: `http://127.0.0.1:8000/admin/` (`admin` / `Play@2026`).

A live server refuses to start with development settings. See `backend/.env.example` and `docker-compose.yml`.
