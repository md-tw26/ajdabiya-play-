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

ضع الهاتف والحاسوب على شبكة Wi-Fi نفسها. يكتب الخادم عند تشغيله سطراً مثل `On a phone (same Wi-Fi) http://192.168.1.5:8000`. في التطبيق اضغط «ابحث عن الخادم»، أو اكتب هذا العنوان بنفسك. إن سألك Windows عن جدار الحماية فاسمح لـ Python بالشبكة الخاصة.

محاكي Android يجد الخادم وحده.

## على الإنترنت، بلا حاسوب (مجاناً)

| الجزء | أين | العنوان |
|---|---|---|
| التطبيق في المتصفح (iPhone والحاسوب وAndroid) | Render، من الفرع `web` | <https://ajdabiyaplay.onrender.com>‎ |
| الخادم ولوحة الإدارة | Render، من المجلد `backend` | <https://ajdabiyaplay-api.onrender.com/admin/>‎ |
| القاعدة والصور | Supabase | |

الملف `render.yaml` يصف الجزأين، وGitHub يبني نسخة المتصفح وحده. لتشغيله من حساب جديد:

1. افتح [رابط النشر على Render](https://render.com/deploy?repo=https://github.com/md-tw26/ajdabiya-play-) واملأ ثلاث خانات:
   - `DATABASE_URL`: في Supabase اضغط **Connect** ثم **Session pooler**، وانسخ السطر كما هو.
   - `DATABASE_PASSWORD`: كلمة مرور القاعدة. إن نسيتها فأنشئ غيرها من **Database** ثم **Settings** ثم **Reset database password**.
   - `SUPABASE_SECRET_KEY`: مفتاح سري من **Settings** ثم **API Keys**. يستعمله الخادم لحفظ الصور.
2. إن أعطاك Render عنواناً مختلفاً للخادم، فاكتبه في `app/live_server.txt`. منه تعرف نسخة المتصفح ونسخة APK أين الخادم.

المفتاح وكلمة المرور يُكتبان في Render فقط: لا في الكود، ولا في GitHub، ولا في محادثة. إن لم يبدأ الخادم، فسجل Render (Logs) يقول ما الذي يجب تصحيحه.

| ما يجب أن تعرفه | |
|---|---|
| المنطقة | تراها في سطر الاتصال، مثل `eu-west-1`. الملف `render.yaml` يضع الخادم في `frankfurt` القريبة من أوروبا. إن كان مشروعك في قارة أخرى فغيّر `region` في الملف قبل النشر، وإلا صار التطبيق بطيئاً |
| النوم | الخادم المجاني ينام بعد 15 دقيقة بلا استعمال، ويستيقظ في نحو دقيقة. التطبيق ينتظره ويخبرك |
| لوحة الإدارة | الاسم `admin`. كلمة المرور يولّدها Render في `ADMIN_PASSWORD` |
| وضع التجربة | `TRIAL=1` يضيف بيانات تجريبية ورمز التحقق `123456` ليجرّب أي شخص. احذفه قبل أن يدخل ناس حقيقيون، واربط شركة SMS |

## ملف APK لهاتف Android

| أين تبنيه | ما تفعله |
|---|---|
| على حاسوبك | ثبّت [Android Studio](https://developer.android.com/studio) وافتحه مرة واحدة، ثم شغّل `build_apk.bat` بنقرتين. يظهر `AjdabiyaPlay.apk` في مجلد المشروع |
| على GitHub | يبني GitHub الملف وحده مع كل تعديل ويجرّبه على هاتف افتراضي. تجده في صفحة المستودع تحت **Releases** |

أرسل الملف إلى الهاتف وافتحه، واسمح بالتثبيت من هذا المصدر عندما يسألك Android.

- إن كان في `app/live_server.txt` عنوان خادم، فالنسخة مربوطة به وتعمل من أي مكان.
- إن كان فارغاً، فهي للتجربة: شغّل `start_server.bat` على حاسوبك، واجعل الهاتف على شبكة Wi-Fi نفسها، ثم اضغط «ابحث عن الخادم» في التطبيق.

النسختان موقّعتان بمفتاح تجربة يعرفه الجميع. قبل أن توزّع التطبيق على الناس وقّعه بمفتاحك: أنشئ `app/android/key.properties` كما في [شرح Flutter](https://docs.flutter.dev/deployment/android#sign-the-app).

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
.github/             lets GitHub build the APK and the web version, and try them
docker-compose.yml   a complete live server on a machine of your own
render.yaml          the server on Render, with the database on Supabase
```

---

## English, in short

Open this folder in VS Code and press F5 → **AjdabiyaPlay (server + Chrome)**. The first start creates `backend/.venv`, installs the packages, starts a private PostgreSQL and fills it with sample data. Sample accounts are offered on the sign-in screen; the one-time code while developing is `123456`. Admin site: `http://127.0.0.1:8000/admin/` (`admin` / `Play@2026`).

A live server refuses to start with development settings. See `backend/.env.example` and `docker-compose.yml`.
