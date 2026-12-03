# Indoor Cricket (Flutter client)

One codebase for Android (Play, Amazon, Huawei, Samsung), iOS, Windows and web.
No Firebase or Google Play Services, so it runs on Huawei phones too.

## Run locally

Backend (in `../Game_backend`): `node src/index.js` (port 4000).

App:

```
flutter pub get
flutter run --dart-define=API_URL=http://localhost:4000
```

Web build: `flutter build web --dart-define=API_URL=... --dart-define=WEB_URL=https://your-site`
then serve `build/web`.

- `API_URL` – backend address. Default: `10.0.2.2:4000` on the Android emulator, `localhost:4000` elsewhere.
- `WEB_URL` – base used for share links (`/watch/CODE`, `/broadcast/CODE`).

## APK

GitHub Actions (`.github/workflows/android.yml`) builds a release APK on every push to `main`
against `https://mobileapp.stride-events.net` (override with the repo variable `API_URL`).
Download it from the run's **indoor-cricket-apk** artifact.

The APK is signed with the debug key; fine for sideloading, not for store upload.
Store builds need a real upload keystore.

## Tests

`flutter test` – practice engine tests.
