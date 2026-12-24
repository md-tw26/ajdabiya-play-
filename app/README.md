# AjdabiyaPlay: the app

The Flutter app. How to run everything, the plan and the code are explained in the folder above:
`README.md` and `docs/GUIDE.md`.

```
flutter pub get
flutter run -d chrome        # or a phone, an emulator, Windows
flutter test
```

A build for people needs the server's address:

```
flutter build appbundle --dart-define=API_URL=https://api.example.ly
```
