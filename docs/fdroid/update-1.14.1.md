# F-Droid recipe update: 1.14.1 (Flutter 3.50.2)

Starting with 1.14.1 the project builds with Flutter 3.50.2 (pinned in
`pubspec.yaml` as `>=3.50.0 <4.0.0`, in both GitHub Actions workflows and in
`snap/snapcraft.yaml`). The Android toolchain was raised to the versions
Flutter 3.50 requires: Gradle 9.5.0, Android Gradle Plugin 9.3.1 and Kotlin
2.4.20.

The 1.14.0 recipe pins `flutter@3.44.9`, which no longer satisfies the SDK
constraint, so the new build entry must use the new srclib. Otherwise the
F-Droid build fails during `flutter pub get`, and a build made with a
different Flutter version would not match the reference APK.

## Text for the fdroiddata issue or merge request

Ready to paste into https://gitlab.com/fdroid/fdroiddata/-/work_items/4034
while the request is open, or into a merge request once the app is in the
repository:

> RetroPod 1.14.1 is tagged. From this version on the project requires
> Flutter 3.50.2, so the new build entry needs `flutter@3.50.2` instead of
> `flutter@3.44.9`. The rest of the build steps are unchanged. Note: the
> `disable_battery_optimization` dependency declares INTERNET; since 1.14.1
> the production flavor removes it in
> `android/app/src/production/AndroidManifest.xml`, so the release APK has
> no INTERNET permission.

## Build entry to add

```yaml
  - versionName: 1.14.1
    versionCode: 28
    commit: 1.14.1
    output: build/app/outputs/flutter-apk/app-production-release.apk
    srclibs:
      - flutter@3.50.2
    ndk: 28.2.13676358
    prebuild:
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter config --no-analytics
      - $$flutter$$/bin/flutter pub get
      - $$flutter$$/bin/flutter gen-l10n
    scandelete:
      - .pub-cache
    build:
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter build apk --release --no-pub --flavor=production --target=lib/main.dart
```

And at the end of the recipe:

```yaml
CurrentVersion: 1.14.1
CurrentVersionCode: 28
```

`AutoUpdateMode: Version` copies the last build entry for new tags, so
future versions inherit `flutter@3.50.2`. When Flutter is upgraded again,
the srclib in the recipe has to be updated in the same way.
