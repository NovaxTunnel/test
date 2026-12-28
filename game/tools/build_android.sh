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
if [ -e tmp_anim ]; then
  echo "Refusing to overwrite existing tmp_anim directory."
  exit 1
fi
mkdir -p tmp_anim
trap 'rm -rf "$WORK" "$PWD/tmp_anim"' EXIT

# The source repository intentionally keeps large third-party binary assets out
# of Git. Fetch the exact, licensed upstream files for reproducible CI builds.
ROCKETBOX="https://cdn.jsdelivr.net/gh/microsoft/Microsoft-Rocketbox@0943055db6ec570bcef9f2c8b41c9e5467c808f9"

fetch_asset() {
  local url="$1" destination="$2"
  mkdir -p "$(dirname "$destination")"
  curl --fail --location --retry 5 --retry-all-errors --retry-delay 2 --silent --show-error "$url" -o "$destination"
  test -s "$destination" || { echo "Downloaded asset is empty: $destination"; exit 1; }
}

echo "== Restoring licensed source assets"
fetch_asset "https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Assets/main/Models/CarConcept/glTF-Binary/CarConcept.glb" "assets/vehicles/concept/CarConcept.glb"
fetch_asset "$ROCKETBOX/Assets/Avatars/Adults/Male_Adult_01/Export/Male_Adult_01.fbx" "assets/characters/m1/m1.fbx"
python3 tools/patch_rocketbox_fbx.py "assets/characters/m1/m1.fbx" m002 m1
fetch_asset "$ROCKETBOX/Assets/Avatars/Adults/Female_Adult_01/Export/Female_Adult_01.fbx" "assets/characters/f1/f1.fbx"
python3 tools/patch_rocketbox_fbx.py "assets/characters/f1/f1.fbx" f001 f1
fetch_asset "$ROCKETBOX/Assets/Avatars/Adults/Male_Adult_03/Export/Male_Adult_03.fbx" "assets/characters/m2/m2.fbx"
python3 tools/patch_rocketbox_fbx.py "assets/characters/m2/m2.fbx" m004 m2
fetch_asset "$ROCKETBOX/Assets/Avatars/Adults/Female_Adult_02/Export/Female_Adult_02.fbx" "assets/characters/f2/f2.fbx"
python3 tools/patch_rocketbox_fbx.py "assets/characters/f2/f2.fbx" f002 f2
fetch_asset "$ROCKETBOX/Assets/Avatars/Adults/Male_Adult_04/Export/Male_Adult_04.fbx" "assets/characters/m3/m3.fbx"
fetch_asset "$ROCKETBOX/Assets/Avatars/Adults/Male_Adult_04/Textures/m006_opacity_color.tga" "assets/characters/m3/opacity_color.tga"
python3 tools/patch_rocketbox_fbx.py "assets/characters/m3/m3.fbx" m006 m3
fetch_asset "$ROCKETBOX/Assets/Avatars/Adults/Female_Adult_03/Export/Female_Adult_03.fbx" "assets/characters/f3/f3.fbx"
python3 tools/patch_rocketbox_fbx.py "assets/characters/f3/f3.fbx" f003 f3

# Ensure every required 3D source model is present before Godot import/export.
for model in \
  assets/vehicles/concept/CarConcept.glb \
  assets/characters/m1/m1.fbx assets/characters/f1/f1.fbx \
  assets/characters/m2/m2.fbx assets/characters/f2/f2.fbx \
  assets/characters/m3/m3.fbx assets/characters/f3/f3.fbx; do
  [ -s "$model" ] || { echo "Required 3D model missing: $model"; exit 1; }
done

fetch_asset "$ROCKETBOX/Assets/Animations/all_animations_max_motextr_static/m_idle_neutral_01.max.fbx" "tmp_anim/m_idle.fbx"
fetch_asset "$ROCKETBOX/Assets/Animations/all_animations_max_motextr_static/f_idle_neutral_01.max.fbx" "tmp_anim/f_idle.fbx"
fetch_asset "$ROCKETBOX/Assets/Animations/all_animations_max_motextr_static/m_gestic_talk_neutral_01.max.fbx" "tmp_anim/m_talk.fbx"
fetch_asset "$ROCKETBOX/Assets/Animations/all_animations_max_motextr_static/f_gestic_talk_neutral_01.max.fbx" "tmp_anim/f_talk.fbx"
fetch_asset "$ROCKETBOX/Assets/Animations/all_animations_max_motextr_xy/m_walk_neutral.max.fbx" "tmp_anim/m_walk.fbx"
fetch_asset "$ROCKETBOX/Assets/Animations/all_animations_max_motextr_xy/m_run_neutral.max.fbx" "tmp_anim/m_run.fbx"
fetch_asset "$ROCKETBOX/Assets/Animations/all_animations_max_motextr_xy/f_walk_neutral.max.fbx" "tmp_anim/f_walk.fbx"
fetch_asset "$ROCKETBOX/Assets/Animations/all_animations_max_motextr_xy/f_run_neutral.max.fbx" "tmp_anim/f_run.fbx"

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
"$GODOT" --headless --editor --path "$PWD" --import 2>&1 | tee "$WORK/import.log"

echo "== Building the eight-clip character animation library"
"$GODOT" --headless --path "$PWD" -s tools/extract_anims.gd 2>&1 | tee "$WORK/anims.log"
test -s assets/characters/anims.res || { echo "Animation library was not generated"; exit 1; }

# Godot may log "Cannot open file" during the initial filesystem scan before it
# has created the imported cache. Validate the post-import outputs instead of
# treating those first-scan notices as final failures.
for source in \
  "assets/characters/m1/m1.fbx" \
  "assets/characters/f1/f1.fbx" \
  "assets/characters/m2/m2.fbx" \
  "assets/characters/f2/f2.fbx" \
  "assets/characters/m3/m3.fbx" \
  "assets/characters/f3/f3.fbx"; do
  metadata="$source.import"
  if [ ! -f "$metadata" ]; then
    echo "Missing Godot import metadata: $metadata"
    exit 1
  fi
  # Remove both the res:// prefix and the closing quote from path="res://...".
  imported="$(grep '^path=' "$metadata" | head -n 1 | cut -d '"' -f 2 | sed 's#^res://##')"
  if [ -z "$imported" ] || [ ! -s "$imported" ]; then
    echo "Godot did not generate the imported resource for $source (expected: $imported)"
    exit 1
  fi
done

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

# Export the current complete pack as the rolling base for the next release.
# When a previous base exists, export only changed resources as the user-facing patch.
echo "== Exporting the rolling resource-pack base"
"$GODOT" --headless --path "$PWD" --export-pack "Android" build/mehrava-base.pck 2>&1 | tee "$WORK/pack-base.log"
test -s build/mehrava-base.pck || { echo "Base PCK was not generated"; exit 1; }

if [ -s build/previous-base.pck ]; then
  echo "== Exporting incremental resource patch"
  "$GODOT" --headless --path "$PWD" --export-patch "Android" build/mehrava-update.pck --patches "$PWD/build/previous-base.pck" 2>&1 | tee "$WORK/pack-patch.log"
  test -s build/mehrava-update.pck || { echo "Incremental PCK patch was not generated"; exit 1; }
  sha256sum build/mehrava-update.pck | tee build/mehrava-update.pck.sha256
fi
