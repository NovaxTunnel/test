#!/usr/bin/env bash
# Exports a signed Android APK. Used by GitHub Actions and local builds.
# Required: GODOT (binary path), ANDROID_HOME, JAVA_HOME, export templates installed.
# Optional signing (GitHub Secrets): ANDROID_KEYSTORE_BASE64, ANDROID_KEY_ALIAS,
# ANDROID_KEY_PASSWORD. Without them a throwaway key is used and the file is
# labelled "testkey": it installs, but cannot update a differently signed copy.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${GODOT:?set GODOT to the Godot binary}"
: "${ANDROID_HOME:?}"
: "${JAVA_HOME:?}"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

SETTINGS="${XDG_CONFIG_HOME:-$HOME/.config}/godot/editor_settings-4.4.tres"
mkdir -p "$(dirname "$SETTINGS")"
if [ ! -f "$SETTINGS" ]; then
  printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' > "$SETTINGS"
fi
sed -i '/^export\/android\/\(android_sdk_path\|java_sdk_path\|debug_keystore\)/d' "$SETTINGS"
printf 'export/android/android_sdk_path = "%s"\nexport/android/java_sdk_path = "%s"\n' "$ANDROID_HOME" "$JAVA_HOME" >> "$SETTINGS"

if [ -n "${ANDROID_KEYSTORE_BASE64:-}" ] && [ -n "${ANDROID_KEY_ALIAS:-}" ] && [ -n "${ANDROID_KEY_PASSWORD:-}" ]; then
  echo "$ANDROID_KEYSTORE_BASE64" | base64 -d > "$WORK/key.jks"
  export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$ANDROID_KEY_ALIAS"
  export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$ANDROID_KEY_PASSWORD"
  LABEL="release"
else
  echo "::warning::Signing secrets are not configured; signing with a temporary test key."
  "$JAVA_HOME/bin/keytool" -genkeypair -keystore "$WORK/key.jks" -storepass petarena-test -keypass petarena-test \
    -alias testkey -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Pet Arena Test" >/dev/null 2>&1
  export GODOT_ANDROID_KEYSTORE_RELEASE_USER="testkey"
  export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="petarena-test"
  LABEL="testkey"
fi
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$WORK/key.jks"

mkdir -p build
rm -f build/*.apk build/*.idsig
OUT="build/PetArena-$LABEL.apk"
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --export-release "Android" "$OUT" 2>&1 | tee build/export.log

test -s "$OUT" || { echo "::error::APK was not produced"; exit 1; }
BT="$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)"
"$BT/apksigner" verify --verbose "$OUT" | head -5
"$BT/aapt2" dump badging "$OUT" | grep -E "^package|[sS]dkVersion|uses-permission|native-code|application-label:" || true
# The engine must have packed the game data, not just the runtime.
[ "$(unzip -l "$OUT" | grep -c "assets/resources/pets")" -ge 100 ] || { echo "::error::pet data missing from APK"; exit 1; }
rm -f build/*.idsig
ls -la "$OUT"
