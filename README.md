# Nirmaan Khata

Construction cost book for Android, iPhone and iPad. Built with Flutter. Works without internet.

## Get the Android app (no software to install)

GitHub builds the app for you, free.

1. Make an account at github.com and create a new repository. Choose **Private**.
2. Install GitHub Desktop, clone the empty repository, and copy everything from this folder into it, including the hidden `.github` folder. Commit and push.
3. On github.com open the repository, then the **Actions** tab. Wait for "Build apps" to turn green (about 10 minutes).
4. Open that run and download **NirmaanKhata-Android-APK**. Unzip it and send `app-release.apk` to your phone.
5. Open the file on the phone and allow "Install unknown apps" when asked.

**NirmaanKhata-PlayStore-AAB** is the file for the Play Store. Publishing needs a Google Play developer account.

## Get the iPhone and iPad app

Apple needs a Mac with Xcode and an Apple Developer account (paid, yearly) to put an app on phones for long-term use.

1. On the Mac install Xcode and Flutter 3.50.2, then run `flutter pub get` in this folder.
2. Open `ios/Runner.xcworkspace`. Under Runner > Signing & Capabilities choose your team. If Apple says the bundle ID is taken, use your own.
3. Run `flutter build ipa`, then upload the result with Apple's Transporter app. Install it through TestFlight or the App Store.

To check that the iOS app builds without a Mac: Actions > Build apps > Run workflow. That copy is unsigned, so it cannot be installed.

## Build on your own computer

Install Flutter 3.50.2 and Android Studio, then:

    flutter pub get
    flutter test
    flutter build apk --release

The app is saved at `build/app/outputs/flutter-apk/app-release.apk`.

## Keep your records safe when updating

- Install a new version over the old one. Do not uninstall first: uninstalling deletes the records.
- Keep the `android/signing` folder. Android accepts an update only if it is signed with the same key. Keep the repository private, because the key is in it.
- For each new version raise the number in `pubspec.yaml`, for example `1.0.1+2`.
- Save a backup from Settings every week or two, to Google Drive, iCloud or WhatsApp. It is one file with all projects, entries and bill photos.

## Where things are

| Folder | What it does |
|---|---|
| `lib/core` | Money maths, dates, categories, totals |
| `lib/data` | SQLite database, backup and restore |
| `lib/device` | Camera, files and sharing on the phone |
| `lib/report` | PDF and Excel reports |
| `lib/ui` | Screens, charts and colours |
| `test` | Checks for every calculation |

To add a material, worker type or expense type, edit the lists in `lib/core/catalog.dart`.

The Mukta font is used under the SIL Open Font License.
