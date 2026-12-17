---
name: watch-face-build
description: Validates, builds (APK and AAB), signs, and checks memory footprint for this Wear OS Watch Face Format v2 project without Gradle.
---
# Concentric Watch Face Build & Validation

This repository is a resource-only (`android:hasCode="false"`) Wear OS Watch Face Format (WFF) v2 project (`AndroidManifest.xml` + `res/`). It does not use Gradle; build artifacts should go into `out/` (gitignored) or a temporary directory.

## Installed Tools

Provided by `.agents/setup.sh`:
- `wff-validator` — Google's official WFF XML schema validator
- `wff-memory-footprint` — Google's official WFF memory footprint evaluator
- `bundletool` — Android App Bundle builder/validator
- `aapt2`, `zipalign`, `apksigner` — Android SDK Build-Tools (on `PATH`)
- `android` — Android CLI (`$ANDROID_HOME` defaults to `/opt/android-sdk`)
- `~/.android/debug.keystore` — Debug signing keystore (`alias=androiddebugkey`, `pass=android`)

## 1. Validate Watch Face XML (WFF v2)

```bash
wff-validator 2 res/raw/watchface.xml
```

## 2. Build & Sign Debug APK

```bash
mkdir -p out
ANDROID_JAR="$(ls -d "${ANDROID_HOME:-/opt/android-sdk}"/platforms/android-*/android.jar | sort -V | tail -n 1)"

aapt2 compile --dir res -o out/compiled_res.zip
aapt2 link \
  -I "$ANDROID_JAR" \
  --manifest AndroidManifest.xml \
  -o out/unaligned.apk \
  out/compiled_res.zip

zipalign -f -p 4 out/unaligned.apk out/aligned.apk
apksigner sign \
  --ks "$HOME/.android/debug.keystore" \
  --ks-key-alias androiddebugkey \
  --ks-pass pass:android \
  --key-pass pass:android \
  --out out/concentric-debug.apk \
  out/aligned.apk

apksigner verify out/concentric-debug.apk
```

## 3. Build & Validate Android App Bundle (AAB)

```bash
mkdir -p out/aab-base/manifest
ANDROID_JAR="$(ls -d "${ANDROID_HOME:-/opt/android-sdk}"/platforms/android-*/android.jar | sort -V | tail -n 1)"

aapt2 compile --dir res -o out/compiled_res.zip
aapt2 link \
  --proto-format \
  -I "$ANDROID_JAR" \
  --manifest AndroidManifest.xml \
  -o out/proto.apk \
  out/compiled_res.zip

rm -rf out/aab-base && mkdir -p out/aab-base/manifest
unzip -q out/proto.apk -d out/aab-base
mv out/aab-base/AndroidManifest.xml out/aab-base/manifest/AndroidManifest.xml
(cd out/aab-base && zip -q -r ../base.zip .)
rm -f out/concentric.aab
bundletool build-bundle --modules=out/base.zip --output=out/concentric.aab
bundletool validate --bundle=out/concentric.aab
```

## 4. Check Wear OS Memory Footprint

Wear OS limits WFF watch faces to 10 MB in ambient mode and 100 MB in active mode:

```bash
wff-memory-footprint \
  --watch-face out/concentric-debug.apk \
  --schema-version 2 \
  --ambient-limit-mb 10 \
  --active-limit-mb 100
```
