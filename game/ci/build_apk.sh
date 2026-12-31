#!/usr/bin/env bash
# Exports an Android APK signed with the permanent release keystore.
# Required GitHub Secrets: ANDROID_KEYSTORE_BASE64, ANDROID_KEY_ALIAS,
# ANDROID_KEY_PASSWORD. Never publish an APK with a temporary signing key.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${GODOT:?set GODOT to the Godot binary}"
: "${ANDROID_HOME:?}"
: "${JAVA_HOME:?}"

# Fail closed: all permanent signing secrets must be present.
for name in ANDROID_KEYSTORE_BASE64 ANDROID_KEY_ALIAS ANDROID_KEY_PASSWORD; do
  if [ -z "${!name:-}" ]; then
    echo "::error::Required GitHub Secret $name is missing. Configure all Android signing secrets before building."
    exit 1
  fi
done

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# Decode and validate the permanent keystore before exporting.
if ! printf '%s' "$ANDROID_KEYSTORE_BASE64" | base64 --decode > "$WORK/key.jks"; then
  echo "::error::ANDROID_KEYSTORE_BASE64 is not valid Base64."
  exit 1
fi
if [ ! -s "$WORK/key.jks" ]; then
  echo "::error::Decoded Android keystore is empty."
  exit 1
fi
if ! "$JAVA_HOME/bin/keytool" -list -keystore "$WORK/key.jks" -storepass "$ANDROID_KEY_PASSWORD" -alias "$ANDROID_KEY_ALIAS" >/dev/null 2>&1; then
  echo "::error::Keystore, alias, or password is invalid. Check the three Android signing secrets."
  exit 1
fi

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
LABEL="release"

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
