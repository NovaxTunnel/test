#!/usr/bin/env bash
# Android TV build using the Gradle template for the Leanback launcher intent.
# The APK shares the phone build signing key and multiplayer protocol.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${GODOT:?set GODOT to the Godot binary}"
: "${ANDROID_HOME:?}"
: "${JAVA_HOME:?}"

for name in ANDROID_KEYSTORE_BASE64 ANDROID_KEY_ALIAS ANDROID_KEY_PASSWORD; do
  if [ -z "${!name:-}" ]; then
    echo "::error::Required GitHub Secret $name is missing."
    exit 1
  fi
done

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
printf '%s' "$ANDROID_KEYSTORE_BASE64" | base64 --decode > "$WORK/key.jks"
test -s "$WORK/key.jks"
"$JAVA_HOME/bin/keytool" -list -keystore "$WORK/key.jks" -storepass "$ANDROID_KEY_PASSWORD" -alias "$ANDROID_KEY_ALIAS" >/dev/null

SETTINGS="${XDG_CONFIG_HOME:-$HOME/.config}/godot/editor_settings-4.4.tres"
mkdir -p "$(dirname "$SETTINGS")"
if [ ! -f "$SETTINGS" ]; then
  printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' > "$SETTINGS"
fi
sed -i '/^export\/android\/\(android_sdk_path\|java_sdk_path\|debug_keystore\)/d' "$SETTINGS"
printf 'export/android/android_sdk_path = "%s"\nexport/android/java_sdk_path = "%s"\n' "$ANDROID_HOME" "$JAVA_HOME" >> "$SETTINGS"

export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$WORK/key.jks"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$ANDROID_KEY_ALIAS"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$ANDROID_KEY_PASSWORD"

mkdir -p build
rm -f build/PetArena-AndroidTV.apk build/PetArena-AndroidTV.apk.idsig
rm -rf android/build
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --install-android-build-template
OUT="build/PetArena-AndroidTV.apk"
"$GODOT" --headless --path . --export-release "Android TV" "$OUT" 2>&1 | tee build/export-tv.log
test -s "$OUT"
BT="$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)"
"$BT/apksigner" verify --verbose "$OUT" | head -5
BADGING="$("$BT/aapt2" dump badging "$OUT")"
printf '%s\n' "$BADGING" | grep -E "^package|sdkVersion|native-code|application-label:"
printf '%s\n' "$BADGING" | grep -q "native-code: 'armeabi-v7a'" || { echo "::error::TV APK is not ARMv7 32-bit."; exit 1; }
XML="$("$BT/aapt2" dump xmltree "$OUT" --file AndroidManifest.xml)"
printf '%s\n' "$XML" | grep -q "LEANBACK_LAUNCHER" || { echo "::error::Android TV launcher intent missing."; exit 1; }
[ "$(unzip -l "$OUT" | grep -c "assets/resources/pets")" -ge 100 ] || { echo "::error::pet data missing from TV APK"; exit 1; }
ls -lh "$OUT"
