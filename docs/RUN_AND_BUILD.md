# Run and Build MARKETVERSE

## Requirements
- Flutter stable SDK
- Android Studio or Android command-line SDK
- Android SDK Platform and Build Tools
- Android emulator or USB-debuggable Android device

## Generate Android platform scaffolding

This repository was originally a pure Dart package. From the repository root, run:

```bash
flutter create --platforms=android --org com.marketverse .
```

If Flutter asks to overwrite lib/main.dart or pubspec.yaml, keep the versions committed in this repository. The Android scaffolding command may create a platform project while leaving the app sources intact; inspect the diff before accepting overwrites.

## Get packages and launch

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

## Build a release APK

```bash
flutter build apk --release
```

APK output:
`build/app/outputs/flutter-apk/app-release.apk`

## CI artifact

The GitHub Actions workflow runs Flutter formatting, analysis, tests, and an Android release build. When the workflow succeeds, download the `marketverse-android-apk` artifact from the Actions run page.

## Important
This is a synthetic, local-only virtual financial simulation. It has no real banking, brokerage, payment or real-money features. Do not describe it as a live market or real trading application.
