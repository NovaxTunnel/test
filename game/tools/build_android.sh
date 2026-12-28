#!/usr/bin/env bash
# Imports, tests, exports and verifies the release APK. Used by CI and locally.
# Required env: GODOT (editor binary), ANDROID_HOME, JAVA_HOME.
# Optional env: GODOT_ANDROID_KEYSTORE_RELEASE_PATH/_USER/_PASSWORD (your own signing key).
set -euo pipefail
cd "$(dirname "$0")/.."
: "${GODOT:?set GODOT to the Godot 4.4.1 binary}"
: "${ANDROID_HOME:?set ANDROID_HOME}"
: "${JAVA_HOME:?set JAVA_HOME}"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

keygen() { # path alias password
  "$JAVA_HOME/bin/keytool" -genkeypair -keystore "$1" -alias "$2" -storepass "$3" -keypass "$3" \
    -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Mehrava,O=Mehrava" >/dev/null 2>&1
}

keygen "$WORK/debug.keystore" androiddebugkey android
if [ -z "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}" ]; then
  echo "No release keystore supplied: generating a temporary one (not committed, not reusable)."
  PASS="$(head -c 24 /dev/urandom | base64 | tr -dc 'a-zA-Z0-9')"
  keygen "$WORK/release.keystore" mehrava "$PASS"
  export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$WORK/release.keystore"
  export GODOT_ANDROID_KEYSTORE_RELEASE_USER=mehrava
  export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$PASS"
fi

CONF="${XDG_CONFIG_HOME:-$HOME/.config}/godot"
mkdir -p "$CONF"
cat > "$CONF/editor_settings-4.4.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME"
export/android/debug_keystore = "$WORK/debug.keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
EOF

echo "== Importing resources (Godot editor import pass)"
# --import must run through the editor with an explicit project path. A plain
# --headless --import can start without completing the project's asset import.
"$GODOT" --headless --editor --path "$PWD" --import --quit 2>&1 | tee "$WORK/import.log"
if grep -qE "ERROR: (Cannot open file|Failed loading resource)|SCRIPT ERROR|Parse Error" "$WORK/import.log"; then
  echo "Godot reported errors while importing project resources."
  exit 1
fi

# Confirm the large 3D source assets were actually converted before starting tests.
for source in \
  "assets/vehicles/concept/CarConcept.glb" \
  "assets/characters/m1/m1.fbx" \
  "assets/characters/f1/f1.fbx" \
  "assets/characters/m2/m2.fbx" \
  "assets/characters/f2/f2.fbx" \
  "assets/characters/m3/m3.fbx" \
  "assets/characters/f3/f3.fbx"; do
  if [ ! -f "$source.import" ]; then
    echo "Missing Godot import metadata: $source.import"
    exit 1
  fi
done
if [ ! -d ".godot/imported" ] || ! find ".godot/imported" -type f -print -quit | grep -q .; then
  echo "Godot import pass produced no imported resources."
  exit 1
fi

echo "== Validating scripts and scenes (gameplay test suite)"
timeout 900 "$GODOT" --headless --path "$PWD" --fixed-fps 60 tests/test_runner.tscn 2>&1 | tee "$WORK/test.log"
if grep -qE "SCRIPT ERROR|Parse Error|SHADER ERROR" "$WORK/test.log"; then
  echo "Script or shader errors found"; exit 1
fi
grep -q "0 failed" "$WORK/test.log" || { echo "Tests did not finish cleanly"; exit 1; }

echo "== Exporting release APK"
mkdir -p build
rm -f build/mehrava.apk
"$GODOT" --headless --path "$PWD" --export-release "Android" build/mehrava.apk 2>&1 | tee "$WORK/export.log"

echo "== Verifying APK"
test -s build/mehrava.apk || { echo "APK was not generated"; exit 1; }
BT="$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -n 1)"
"$BT/apksigner" verify --verbose build/mehrava.apk | head -n 6
# aapt exits non-zero on one Godot manifest attribute, so capture its output first.
"$BT/aapt" dump badging build/mehrava.apk >"$WORK/badging.txt" 2>/dev/null || true
grep -E "^package|^sdkVersion|^targetSdkVersion|native-code|^application-label:" "$WORK/badging.txt" || true
grep -q "^package: name='ir.mehrava.shahr'" "$WORK/badging.txt"
unzip -l build/mehrava.apk >"$WORK/list.txt"
grep -q "lib/arm64-v8a/libgodot_android.so" "$WORK/list.txt"
grep -q "strings.fa.translation" "$WORK/list.txt"
ls -lh build/mehrava.apk
sha256sum build/mehrava.apk | tee build/mehrava.apk.sha256
