#!/usr/bin/env bash
# Indian Bus Simulator Online — Google Colab build, test and Android export pipeline.
# All Godot importing, test execution and APK rendering/export happen on Colab.
set -Eeuo pipefail

REPO_DIR="${IBS_REPO_DIR:-/content/ibs}"
CACHE_DIR="${IBS_CACHE_DIR:-/content/ibs-cache}"
GODOT_VERSION="4.8-stable"
GODOT_TAG="4.8.stable"
GODOT_ZIP="Godot_v${GODOT_VERSION}_linux.x86_64.zip"
GODOT_URL="https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}/${GODOT_ZIP}"
TEMPLATES_URL="https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_export_templates.tpz"
ACTION="${IBS_ACTION:-full}"          # full | test | export | setup
PUBLISH="${IBS_PUBLISH:-1}"
APK_NAME="IndianBusSimulatorOnline.apk"
NTFY_TOPIC="${IBS_NTFY_TOPIC:-ibs-colab-7f3a9c2e}"
BUILD_TOOLS_VERSION="${IBS_BUILD_TOOLS:-36.1.0}"
ANDROID_PLATFORM="android-36"
NTFY_URL="https://ntfy.sh/${NTFY_TOPIC}"

section() { printf '\n\033[1;36m==== %s ====\033[0m\n' "$*"; }
fail() { printf '\n\033[1;31mPIPELINE ERROR: %s\033[0m\n' "$*" >&2; publish_log "PIPELINE FAILED: $*"; exit 1; }

notify() {
  # Tiny status relay so the coding agent can read build results without screen scraping.
  curl -fsS --max-time 25 -X POST -H "Title: $1" -d "$2" "$NTFY_URL" >/dev/null 2>&1 || true
}

on_error() {
  local rc=$? line=$1
  echo "PIPELINE ERROR at line $line (exit $rc)"
  publish_log "PIPELINE ERROR line=$line rc=$rc" || true
  exit "$rc"
}

publish_log() {
  local note="${1:-build log}"
  local log_file="${IBS_BUILD_LOG:-/content/ibs-build.log}"
  notify "IBS ${GODOT_VERSION}" "$note"
  [ -f "$log_file" ] || return 0
  python3 - "$log_file" "$NTFY_URL" <<'PY' || true
import sys, urllib.request
path, url = sys.argv[1], sys.argv[2]
data = open(path, 'rb').read().decode('utf-8', 'replace')
chunks = [data[i:i+3000] for i in range(0, len(data), 3000)][-14:]
for i, chunk in enumerate(chunks):
    req = urllib.request.Request(url, data=chunk.encode(), headers={'Title': f'IBS log {i+1}/{len(chunks)}'}, method='POST')
    try:
        urllib.request.urlopen(req, timeout=20).read()
    except Exception as e:
        print('notify log failed:', e)
PY
}

mkdir -p "$CACHE_DIR"

# ---------------------------------------------------------------------------
# 1. Godot 4.8-stable editor (Linux headless capable)
# ---------------------------------------------------------------------------
setup_godot() {
  section "Godot Engine ${GODOT_VERSION}"
  if [ ! -x "$CACHE_DIR/godot/godot" ]; then
    mkdir -p "$CACHE_DIR/godot"
    echo "Downloading $GODOT_URL ..."
    curl -fL --retry 4 --retry-delay 3 "$GODOT_URL" -o "$CACHE_DIR/$GODOT_ZIP"
    unzip -q -o "$CACHE_DIR/$GODOT_ZIP" -d "$CACHE_DIR/godot"
    GODOT_BIN="$(find "$CACHE_DIR/godot" -maxdepth 1 -type f -name 'Godot_v*linux*x86_64' | head -n1)"
    [ -n "$GODOT_BIN" ] || fail "Godot binary not found after unzip"
    mv "$GODOT_BIN" "$CACHE_DIR/godot/godot"
    chmod +x "$CACHE_DIR/godot/godot"
  fi
  export GODOT_BIN="$CACHE_DIR/godot/godot"
  "$GODOT_BIN" --version
}

# ---------------------------------------------------------------------------
# 2. Godot 4.8 export templates
# ---------------------------------------------------------------------------
setup_templates() {
  section "Godot export templates"
  local dest="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${GODOT_TAG}"
  if [ ! -f "$dest/android_release.apk" ] || [ ! -f "$dest/linux_release.x86_64" ]; then
    local tpz="$CACHE_DIR/Godot_v${GODOT_VERSION}_export_templates.tpz"
    [ -f "$tpz" ] || curl -fL --retry 4 --retry-delay 3 "$TEMPLATES_URL" -o "$tpz"
    mkdir -p "$CACHE_DIR/templates_unpack" "$dest"
    unzip -q -o "$tpz" 'templates/*' -d "$CACHE_DIR/templates_unpack"
    cp -f "$CACHE_DIR/templates_unpack/templates/"* "$dest/"
    cat "$dest/version.txt" 2>/dev/null || true
  fi
  ls -lh "$dest/android_release.apk" "$dest/android_debug.apk"
}

# ---------------------------------------------------------------------------
# 3. JDK 17 + Android SDK (build-tools, platform, adb)
# ---------------------------------------------------------------------------
setup_android() {
  section "JDK 17 + Android SDK"
  if ! command -v java >/dev/null 2>&1 || ! java -version 2>&1 | grep -qE 'version "(17|21)'; then
    export DEBIAN_FRONTEND=noninteractive
    apt-get -qq update
    apt-get -qq install -y openjdk-17-jdk-headless unzip zip curl >/dev/null
  fi
  local java_bin
  java_bin="$(readlink -f "$(command -v java)")"
  export JAVA_HOME="${JAVA_HOME:-$(dirname "$(dirname "$java_bin")")}"
  [ -d "$JAVA_HOME/bin" ] || export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64

  export ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-/content/android-sdk}"
  export ANDROID_HOME="$ANDROID_SDK_ROOT"
  mkdir -p "$ANDROID_SDK_ROOT/cmdline-tools"
  if [ ! -x "$ANDROID_SDK_ROOT/cmdline-tools/latest/bin/sdkmanager" ]; then
    curl -fL --retry 3 "https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip" -o "$CACHE_DIR/cmdtools.zip"
    rm -rf "$CACHE_DIR/cmdtools" "$ANDROID_SDK_ROOT/cmdline-tools/latest"
    mkdir -p "$CACHE_DIR/cmdtools"
    unzip -q -o "$CACHE_DIR/cmdtools.zip" -d "$CACHE_DIR/cmdtools"
    mv "$CACHE_DIR/cmdtools/cmdline-tools" "$ANDROID_SDK_ROOT/cmdline-tools/latest"
  fi
  export PATH="$JAVA_HOME/bin:$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$ANDROID_SDK_ROOT/platform-tools:$PATH"
  if [ ! -d "$ANDROID_SDK_ROOT/build-tools/$BUILD_TOOLS_VERSION" ] || [ ! -d "$ANDROID_SDK_ROOT/platforms/$ANDROID_PLATFORM" ]; then
    yes | sdkmanager --sdk_root="$ANDROID_SDK_ROOT" --licenses >/dev/null 2>&1 || true
    sdkmanager --sdk_root="$ANDROID_SDK_ROOT" "platform-tools" "platforms;$ANDROID_PLATFORM" "build-tools;$BUILD_TOOLS_VERSION" >/dev/null
    yes | sdkmanager --sdk_root="$ANDROID_SDK_ROOT" --licenses >/dev/null 2>&1 || true
  fi
  java -version 2>&1 | sed -n '1p' || true
  echo "ANDROID_HOME=$ANDROID_SDK_ROOT"
  ls "$ANDROID_SDK_ROOT/build-tools"
}

write_editor_settings() {
  section "Godot editor settings (Android SDK paths)"
  # Run once so Godot creates its versioned editor settings file, then inject Android paths.
  "$GODOT_BIN" --headless --editor --quit >/dev/null 2>&1 || true
  python3 - "$ANDROID_SDK_ROOT" "$JAVA_HOME" <<'PY'
import glob, os, re, sys
sdk, java_home = sys.argv[1], sys.argv[2]
paths = sorted(glob.glob(os.path.expanduser('~/.config/godot/editor_settings-*.tres')))
if not paths:
    paths = [os.path.expanduser('~/.config/godot/editor_settings-4.tres')]
p = paths[-1]
text = open(p).read() if os.path.exists(p) else '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'
def setkey(text, key, value):
    line = f'{key}={value}'
    if re.search(rf'^{re.escape(key)}=.*$', text, re.M):
        return re.sub(rf'^{re.escape(key)}=.*$', line, text, flags=re.M)
    return text.rstrip() + '\n' + line + '\n'
text = setkey(text, 'export/android/android_sdk_path', f'"{sdk}"')
text = setkey(text, 'export/android/java_sdk_path', f'"{java_home}"')
text = setkey(text, 'export/android/debug_keystore', '"/content/ibs-debug.keystore"')
text = setkey(text, 'export/android/debug_keystore_user', '"androiddebugkey"')
text = setkey(text, 'export/android/debug_keystore_pass', '"android"')
open(p, 'w').write(text)
print('Wrote editor settings:', p)
PY
}

# ---------------------------------------------------------------------------
# 4. Import, test, export
# ---------------------------------------------------------------------------
run_import() {
  section "Importing project (Godot headless)"
  cd "$REPO_DIR"
  timeout --signal=TERM --kill-after=10 240 "$GODOT_BIN" --headless --path "$REPO_DIR" --import --quit 2>&1 | tee /content/ibs-import.log | tail -n 40
  if grep -qE "SCRIPT ERROR|Failed to load script|Failed to compile" /content/ibs-import.log; then
    echo "---- parse / compile errors from import ----"
    grep -E "SCRIPT ERROR|Failed to load|Failed to compile|Parse Error|Compile Error|at: GDScript|at: load" /content/ibs-import.log | head -n 80
    fail "Project scripts failed to parse/compile during import"
  fi
  return 0
}

run_precheck() {
  section "Script parse pre-check (3 frames)"
  cd "$REPO_DIR"
  timeout --signal=TERM --kill-after=5 120 "$GODOT_BIN" --headless --path "$REPO_DIR" res://tests/test_runner.tscn --quit-after 3 > /content/ibs-precheck.log 2>&1 || true
  if grep -qE "SCRIPT ERROR|Failed to load script|Failed to compile|Parse Error" /content/ibs-precheck.log; then
    echo "---- pre-check errors ----"
    grep -E "SCRIPT ERROR|Failed to load|Failed to compile|Parse Error|Compile Error|at: GDScript|at: load" /content/ibs-precheck.log | head -n 80
    fail "Script parse pre-check failed"
  fi
  echo "Pre-check clean."
}

run_tests() {
  section "Automated GDScript test suite"
  cd "$REPO_DIR"
  timeout --signal=TERM --kill-after=10 "${IBS_TEST_TIMEOUT:-420}" "$GODOT_BIN" --headless --path "$REPO_DIR" res://tests/test_runner.tscn 2>&1 | tee /content/ibs-tests.log
  local rc=${PIPESTATUS[0]}
  [ "$rc" -eq 0 ] || fail "Test suite failed (exit $rc)"
  echo "Tests passed."
}

start_log_relay() {
  # Streams build log chunks to ntfy while the pipeline runs (the notebook captures stdout only at the end).
  [ "${IBS_RELAY:-1}" = "1" ] || return 0
  local log_file="${IBS_BUILD_LOG:-/content/ibs-build.log}"
  : > "$log_file" 2>/dev/null || true
  python3 - "$log_file" "$NTFY_URL" <<'PY' &
import os, re, sys, time, urllib.request
path, url = sys.argv[1], sys.argv[2]
ansi = re.compile(r'\x1b\[[0-9;]*[A-Za-z]')
offset = 0
while True:
    time.sleep(5)
    try:
        size = os.path.getsize(path)
        if size <= offset:
            continue
        with open(path, 'rb') as f:
            f.seek(offset)
            data = f.read(3200)
        offset += len(data)
        text = ansi.sub('', data.decode('utf-8', 'replace'))
        req = urllib.request.Request(url, data=text.encode(), headers={'Title': 'IBS live ' + time.strftime('%H:%M:%S', time.gmtime())}, method='POST')
        try:
            urllib.request.urlopen(req, timeout=10).read()
        except Exception:
            pass
    except Exception:
        pass
PY
  RELAY_PID=$!
  trap 'kill "$RELAY_PID" 2>/dev/null || true' EXIT
}

migrate_export_preset() {
  section "Preparing Android export preset"
  cd "$REPO_DIR"
  if [ ! -f /content/ibs-release.keystore ]; then
    keytool -genkeypair -v -keystore /content/ibs-release.keystore -alias ibsrelease \
      -keyalg RSA -keysize 2048 -validity 10000 \
      -storepass ibs-colab-2026 -keypass ibs-colab-2026 \
      -dname "CN=Indian Bus Simulator Online, OU=Games, O=IBS, L=Delhi, S=Delhi, C=IN" >/dev/null 2>&1
  fi
  python3 - "$REPO_DIR/export_presets.cfg" "$ANDROID_SDK_ROOT" "$JAVA_HOME" <<'PY'
import os, sys, re
p, sdk, java_home = sys.argv[1:4]
if not os.path.exists(p):
    sys.exit(0)
t = open(p).read()
# Keep the repository preset machine-independent; inject Colab paths only in the Colab working copy.
def setkey(text, key, value):
    line = '%s=%s' % (key, value)
    if re.search(r'^%s=.*$' % re.escape(key), text, flags=re.M):
        return re.sub(r'^%s=.*$' % re.escape(key), lambda m: line, text, flags=re.M)
    return text.rstrip() + '\n' + line + '\n'
t = setkey(t, 'android_sdk_path', '"%s"' % sdk)
t = setkey(t, 'java_sdk_path', '"%s"' % java_home)
ks = '/content/ibs-release.keystore'
t = setkey(t, 'keystore/release', '"%s"' % ks)
t = setkey(t, 'keystore/release_user', '"ibsrelease"')
t = setkey(t, 'keystore/release_password', '"ibs-colab-2026"')
# Ensure keystore entries live in the options section, not after some other section header.
lines = t.splitlines()
first_hdr = None
for i, line in enumerate(lines):
    if line.strip() == '[preset.0.options]':
        first_hdr = i
        break
if first_hdr is None:
    lines += ['', '[preset.0.options]']
    first_hdr = len(lines) - 1
ks_keys = {}
clean = []
for line in lines:
    m = re.match(r'^(keystore/[a-z_]+)=', line)
    if m:
        ks_keys[m.group(1)] = line
    else:
        clean.append(line)
last_hdr = 0
for i, line in enumerate(clean):
    if line.startswith('['):
        last_hdr = i
if last_hdr <= first_hdr:
    clean += [''] + list(ks_keys.values())
else:
    # Insert before the section that follows preset.0.options.
    insert_at = len(clean)
    for i in range(first_hdr + 1, len(clean)):
        if clean[i].startswith('['):
            insert_at = i
            break
    todo = [ks_keys[k] for k in ['keystore/debug', 'keystore/debug_user', 'keystore/debug_password', 'keystore/release', 'keystore/release_user', 'keystore/release_password'] if k in ks_keys]
    clean[insert_at:insert_at] = todo
open(p, 'w').write('\n'.join(clean) + '\n')
print('Patched export_presets.cfg for Colab.')
PY
}

run_export() {
  section "Exporting Android APK"
  migrate_export_preset
  cd "$REPO_DIR"
  rm -f "/content/$APK_NAME"
  timeout --signal=TERM --kill-after=10 "${IBS_EXPORT_TIMEOUT:-600}" "$GODOT_BIN" --headless --path "$REPO_DIR" --export-release "Android" "/content/$APK_NAME" 2>&1 | tee /content/ibs-export.log | tail -n 60
  local rc=${PIPESTATUS[0]}
  [ "$rc" -eq 0 ] || fail "Android export failed (exit $rc)"
  [ -f "/content/$APK_NAME" ] || fail "APK was not produced"
  local bt
  bt="$(find "$ANDROID_SDK_ROOT/build-tools" -maxdepth 1 -mindepth 1 -type d | sort -V | tail -n 1)"
  echo "Using Android build-tools: $bt"
  "$bt/aapt2" dump badging "/content/$APK_NAME" > /content/ibs-badging.txt 2>&1 || true
  grep -E '^(package|application-label|sdkVersion|targetSdkVersion|native-code)' /content/ibs-badging.txt || true
  "$bt/apksigner" verify --verbose "/content/$APK_NAME" > /content/ibs-apksigner.txt 2>&1 || true
  grep -E 'Verifies|Verified using' /content/ibs-apksigner.txt || true
  "$bt/zipalign" -c -P 16 -v 4 "/content/$APK_NAME" > /content/ibs-zipalign.txt 2>&1 || true
  grep -E 'Verification (succeeded|FAILED)' /content/ibs-zipalign.txt || true
  sha256sum "/content/$APK_NAME"
  ls -lh "/content/$APK_NAME"
}

publish_artifact() {
  [ "$PUBLISH" = "1" ] || return 0
  section "Publishing build artifact to GitHub Release"
  local f="/content/$APK_NAME"
  [ -f "$f" ] || return 0
  local sha
  sha="$(sha256sum "$f" | cut -d' ' -f1)"
  echo "IBS_APK_SHA256=$sha"
  echo "IBS_APK_SIZE=$(du -h "$f" | cut -f1)"
  # Upload APK as a release asset via the GitHub REST API (no temp host needed).
  local token="${IBS_GH_TOKEN:-}"
  local rel_id="${IBS_RELEASE_ID:-505153706}"
  if [ -z "$token" ]; then
    echo "IBS_GH_TOKEN not set — skipping GitHub Release asset upload."
    notify "IBS ARTIFACT READY" "no-upload sha=$sha size=$(du -h "$f" | cut -f1)"
    return 0
  fi
  local upload_url="https://uploads.github.com/repos/shadow12145s/indian-bus-simulator-online/releases/${rel_id}/assets?name=IndianBusSimulatorOnline.apk"
  local http_code
  http_code="$(curl -fsSL --max-time 300 -w '%{http_code}' -o /content/ibs-release-asset.json     -H "Authorization: Bearer $token"     -H "Content-Type: application/octet-stream"     --data-binary "@$f"     "$upload_url" 2>/dev/null || true)"
  if [ "$http_code" = "201" ]; then
    local asset_url
    asset_url="$(python3 -c "import json;print(json.load(open('/content/ibs-release-asset.json'))['browser_download_url'])" 2>/dev/null || echo "")"
    echo "IBS_ARTIFACT_URL=$asset_url"
    notify "IBS ARTIFACT READY" "URL=$asset_url"$'
'"SHA256=$sha"$'
'"SIZE=$(du -h "$f" | cut -f1)"
  else
    echo "Upload HTTP $http_code"
    cat /content/ibs-release-asset.json 2>/dev/null || true
    notify "IBS ARTIFACT READY" "upload-failed http=$http_code sha=$sha size=$(du -h "$f" | cut -f1)"
  fi
}

main() {
  trap 'on_error $LINENO' ERR
  # Clean up anything left behind by an interrupted earlier run in the same runtime.
  pkill -f 'tests/test_runner.tscn' 2>/dev/null || true
  pkill -f 'dedicated_server.tscn' 2>/dev/null || true
  pkill -f -- '--export-release' 2>/dev/null || true
  start_log_relay
  section "Pipeline start $(date -u +%FT%TZ)"
  setup_godot
  if [ "$ACTION" = "setup" ]; then return 0; fi
  setup_templates
  setup_android
  write_editor_settings
  if [ "$ACTION" = "full" ] || [ "$ACTION" = "test" ]; then
    run_import
    run_precheck
    run_tests
  fi
  if [ "$ACTION" = "full" ] || [ "$ACTION" = "export" ]; then
    run_import
    run_export
    publish_artifact
  fi
  section "DONE (${ACTION})"
  notify "IBS PIPELINE DONE" "action=${ACTION} status=success"
  publish_log "action=${ACTION} status=success"
}

main "$@"
