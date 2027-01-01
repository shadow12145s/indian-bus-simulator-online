#!/usr/bin/env bash
# Indian Bus Simulator Online v2.0 — Google Colab T4 GPU build, bake, test & APK pipeline.
# All asset baking, Godot importing, testing and Android export happen on Colab T4 GPU.
set -Eeuo pipefail

REPO_DIR="${IBS_REPO_DIR:-/content/ibs}"
CACHE_DIR="${IBS_CACHE_DIR:-/content/ibs-cache}"
GODOT_VERSION="4.8-stable"
GODOT_TAG="4.8.stable"
GODOT_ZIP="Godot_v${GODOT_VERSION}_linux.x86_64.zip"
GODOT_URL="https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}/${GODOT_ZIP}"
TEMPLATES_URL="https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_export_templates.tpz"
ACTION="${IBS_ACTION:-full}"          # full | bake | test | export | setup
PUBLISH="${IBS_PUBLISH:-1}"
SKIP_BAKE="${IBS_SKIP_BAKE:-0}"
APK_NAME="IndianBusSimulatorOnline-v3.1.apk"
WEB_ZIP_NAME="IndianBusSimulatorOnline-v3.1-web.zip"
RELEASE_TAG="${IBS_RELEASE_TAG:-v3.1.0}"
NTFY_TOPIC="${IBS_NTFY_TOPIC:-ibs-colab-7f3a9c2e}"
BUILD_TOOLS_VERSION="${IBS_BUILD_TOOLS:-36.1.0}"
ANDROID_PLATFORM="android-36"
NTFY_URL="https://ntfy.sh/${NTFY_TOPIC}"

section() { printf '\n\033[1;36m==== %s ====\033[0m\n' "$*"; }
fail() { printf '\n\033[1;31mPIPELINE ERROR: %s\033[0m\n' "$*" >&2; publish_log "PIPELINE FAILED: $*"; exit 1; }

notify() {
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
  notify "IBS v2 ${GODOT_VERSION}" "$note"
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
    except Exception:
        pass
PY
}

mkdir -p "$CACHE_DIR"

check_gpu() {
  section "Colab GPU check"
  if command -v nvidia-smi >/dev/null 2>&1; then
    nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv,noheader || true
  else
    echo "WARNING: nvidia-smi not found — running on CPU fallback."
  fi
}

bake_assets() {
  if [ "$SKIP_BAKE" = "1" ]; then
    echo "IBS_SKIP_BAKE=1 — skipping HD asset baking."
    return 0
  fi
  if [ "${IBS_FORCE_BAKE:-0}" != "1" ] && [ -f "$REPO_DIR/assets/baked/music/ghat_serenity.wav" ] && [ -f "$REPO_DIR/assets/baked/sky/sky_sunset_sunny.png" ]; then
    echo "Baked HD assets already present on Colab disk — reusing (set IBS_FORCE_BAKE=1 to rebake)."
    du -sh "$REPO_DIR/assets/baked" "$REPO_DIR/assets/baked"/* 2>/dev/null || true
    return 0
  fi
  section "T4 GPU Asset Baker (2K PBR + 4K Skies + 48 kHz Stereo Audio/Music)"
  python3 -c "import PIL, numpy" 2>/dev/null || pip install -q pillow numpy
  IBS_REPO_DIR="$REPO_DIR" python3 "$REPO_DIR/colab/bake_assets_t4.py"
  du -sh "$REPO_DIR/assets/baked" "$REPO_DIR/assets/baked"/* 2>/dev/null || true
}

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
  local cmdtools="$ANDROID_SDK_ROOT/cmdline-tools/latest"
  if [ ! -x "$cmdtools/bin/sdkmanager" ]; then
    mkdir -p "$ANDROID_SDK_ROOT/cmdline-tools"
    local url="https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip"
    curl -fL --retry 4 "$url" -o "$CACHE_DIR/cmdline-tools.zip"
    rm -rf "$CACHE_DIR/clt_tmp" "$cmdtools"
    unzip -q "$CACHE_DIR/cmdline-tools.zip" -d "$CACHE_DIR/clt_tmp"
    mv "$CACHE_DIR/clt_tmp/cmdline-tools" "$cmdtools"
  fi
  yes | "$cmdtools/bin/sdkmanager" --sdk_root="$ANDROID_SDK_ROOT" --licenses >/dev/null 2>&1 || true
  if [ ! -d "$ANDROID_SDK_ROOT/build-tools/${BUILD_TOOLS_VERSION}" ] || [ ! -d "$ANDROID_SDK_ROOT/platforms/${ANDROID_PLATFORM}" ]; then
    "$cmdtools/bin/sdkmanager" --sdk_root="$ANDROID_SDK_ROOT" \
      "platform-tools" "platforms;${ANDROID_PLATFORM}" "build-tools;${BUILD_TOOLS_VERSION}" >/dev/null
  fi
  export PATH="$ANDROID_SDK_ROOT/platform-tools:$ANDROID_SDK_ROOT/build-tools/${BUILD_TOOLS_VERSION}:$PATH"
  echo "JAVA_HOME=$JAVA_HOME"
  echo "ANDROID_SDK_ROOT=$ANDROID_SDK_ROOT"
  ls "$ANDROID_SDK_ROOT/build-tools"
}

write_editor_settings() {
  section "Godot editor settings"
  local cfg_dir="${XDG_CONFIG_HOME:-$HOME/.config}/godot"
  mkdir -p "$cfg_dir"
  local settings_file="$cfg_dir/editor_settings-4.8.tres"
  cat > "$settings_file" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "${JAVA_HOME}"
export/android/android_sdk_path = "${ANDROID_SDK_ROOT}"
export/android/debug_keystore = "/content/ibs-release.keystore"
export/android/debug_keystore_user = "ibsrelease"
export/android/debug_keystore_pass = "ibs-colab-2026"
EOF
  if [ ! -f /content/ibs-release.keystore ]; then
    keytool -genkeypair -v -keystore /content/ibs-release.keystore \
      -alias ibsrelease -keyalg RSA -keysize 2048 -validity 10000 \
      -storepass ibs-colab-2026 -keypass ibs-colab-2026 \
      -dname "CN=Indian Bus Simulator Online, OU=Mobile, O=BharatSim, L=New Delhi, S=DL, C=IN" >/dev/null 2>&1
  fi
}

run_import() {
  section "Godot headless import"
  "$GODOT_BIN" --headless --path "$REPO_DIR" --import --quit 2>&1 | tee /content/ibs-import.log
  if grep -qE "SCRIPT ERROR:|Parse Error:" /content/ibs-import.log; then
    fail "Script parse error during import"
  fi
}

run_precheck() {
  section "3-frame script pre-check"
  "$GODOT_BIN" --headless --path "$REPO_DIR" --quit-after 3 res://scenes/main.tscn 2>&1 | tee /content/ibs-precheck.log
  if grep -qE "SCRIPT ERROR:|Parse Error:" /content/ibs-precheck.log; then
    fail "Script error in main scene pre-check"
  fi
}

run_tests() {
  section "Automated test suite"
  timeout "${IBS_TEST_TIMEOUT:-480}" "$GODOT_BIN" --headless --path "$REPO_DIR" res://tests/test_runner.tscn 2>&1 | tee /content/ibs-test.log
  grep -q "IBS_TEST_ALL_PASSED" /content/ibs-test.log || fail "Automated test suite failed"
}

prepare_brand_icons() {
  section "Generating Android launcher icons from official logo"
  [ -f "$REPO_DIR/assets/logo.jpg" ] || { echo "assets/logo.jpg not found — keeping default icon"; return 0; }
  python3 -c "import PIL" 2>/dev/null || pip install -q pillow
  python3 - "$REPO_DIR" <<'PY'
from pathlib import Path
from PIL import Image
import sys
root = Path(sys.argv[1])
src = Image.open(root / "assets" / "logo.jpg").convert("RGBA")
w, h = src.size
side = max(w, h)
def make_square(size, pad=0.0):
    bg = Image.new("RGBA", (size, size), (6, 9, 16, 255))
    inner = int(size * (1.0 - pad * 2.0))
    scale = min(inner / w, inner / h)
    nw, nh = max(1, int(w * scale)), max(1, int(h * scale))
    rs = src.resize((nw, nh), Image.LANCZOS)
    bg.paste(rs, ((size - nw) // 2, (size - nh) // 2), rs)
    return bg
make_square(512, 0.02).save(root / "assets" / "icon.png")
make_square(192, 0.02).save(root / "assets" / "icon_192.png")
make_square(432, 0.14).save(root / "assets" / "icon_432_fg.png")
Image.new("RGBA", (432, 432), (8, 12, 22, 255)).save(root / "assets" / "icon_432_bg.png")
print("Generated icon.png, icon_192.png, icon_432_fg.png, icon_432_bg.png")
PY
}

run_web_export_and_qa() {
  section "Web export + Automated Browser QA (Playwright Chromium)"
  mkdir -p "$REPO_DIR/build/web"
  rm -rf "$REPO_DIR/build/web/"*
  timeout "${IBS_WEB_EXPORT_TIMEOUT:-420}" "$GODOT_BIN" --headless --path "$REPO_DIR" --export-release "Web" "$REPO_DIR/build/web/index.html" 2>&1 | tee /content/ibs-web-export.log
  [ -f "$REPO_DIR/build/web/index.html" ] || fail "Web index.html missing after export"
  (cd "$REPO_DIR/build/web" && zip -q -r "$REPO_DIR/build/${WEB_ZIP_NAME}" .)
  du -sh "$REPO_DIR/build/web" "$REPO_DIR/build/${WEB_ZIP_NAME}" || true
  if [ "${IBS_SKIP_WEB_QA:-0}" != "1" ]; then
    python3 -c "import playwright" 2>/dev/null || pip install -q playwright
    python3 -m playwright install chromium >/dev/null 2>&1 || true
    python3 -m playwright install-deps chromium >/dev/null 2>&1 || true
    IBS_REPO_DIR="$REPO_DIR" python3 "$REPO_DIR/colab/web_qa_playwright.py" 2>&1 | tee /content/ibs-web-qa.log || true
    notify "IBS v3 WEB QA" "$(tail -n 6 /content/ibs-web-qa.log | tr '\n' ' ' | cut -c1-400)"
  fi
}

run_export() {
  section "Android APK export (release)"
  mkdir -p "$REPO_DIR/build"
  # Patch release keystore into export_presets.cfg for Colab signing
  python3 - "$REPO_DIR/export_presets.cfg" <<'PY'
import re, sys
p = sys.argv[1]
txt = open(p, "r", encoding="utf-8").read()
repl = {
    'keystore/debug=': 'keystore/debug="/content/ibs-release.keystore"',
    'keystore/debug_user=': 'keystore/debug_user="ibsrelease"',
    'keystore/debug_password=': 'keystore/debug_password="ibs-colab-2026"',
    'keystore/release=': 'keystore/release="/content/ibs-release.keystore"',
    'keystore/release_user=': 'keystore/release_user="ibsrelease"',
    'keystore/release_password=': 'keystore/release_password="ibs-colab-2026"',
    'launcher_icons/main_192x192=': 'launcher_icons/main_192x192="res://assets/icon_192.png"',
    'launcher_icons/adaptive_foreground_432x432=': 'launcher_icons/adaptive_foreground_432x432="res://assets/icon_432_fg.png"',
    'launcher_icons/adaptive_background_432x432=': 'launcher_icons/adaptive_background_432x432="res://assets/icon_432_bg.png"',
}
for k, v in repl.items():
    txt = re.sub(rf'^{re.escape(k)}.*$', v, txt, flags=re.M)
open(p, "w", encoding="utf-8").write(txt)
print("Patched export_presets.cfg with Colab release keystore.")
PY
  local out_apk="$REPO_DIR/build/${APK_NAME}"
  rm -f "$out_apk"
  timeout "${IBS_EXPORT_TIMEOUT:-900}" "$GODOT_BIN" --headless --path "$REPO_DIR" --export-release "Android" "$out_apk" 2>&1 | tee /content/ibs-export.log
  [ -f "$out_apk" ] || fail "APK file missing after export"
  local bt
  bt="$(ls -1 "$ANDROID_SDK_ROOT/build-tools" | sort -V | tail -n1)"
  "$ANDROID_SDK_ROOT/build-tools/${bt}/apksigner" verify --verbose "$out_apk" | awk 'NR<=12'
  "$ANDROID_SDK_ROOT/build-tools/${bt}/zipalign" -c 4 "$out_apk" && echo "zipalign OK"
  "$ANDROID_SDK_ROOT/build-tools/${bt}/aapt2" dump badging "$out_apk" | awk 'NR<=10'
  du -sh "$REPO_DIR/assets/baked" "$REPO_DIR/assets/baked"/* 2>/dev/null || true
  local sha size bytes
  sha="$(sha256sum "$out_apk" | awk '{print $1}')"
  size="$(du -h "$out_apk" | cut -f1)"
  bytes="$(stat -c%s "$out_apk")"
  echo "APK_PATH=$out_apk"
  echo "APK_SIZE=$size (${bytes} bytes)"
  echo "APK_SHA256=$sha"
  notify "IBS v2 APK BUILT" "SIZE=$size (${bytes} bytes) SHA256=$sha"
}

publish_artifact() {
  [ "$PUBLISH" = "1" ] || return 0
  local f="$REPO_DIR/build/${APK_NAME}"
  [ -f "$f" ] || return 0
  local sha size
  sha="$(sha256sum "$f" | awk '{print $1}')"
  size="$(du -h "$f" | cut -f1)"
  local token="${IBS_GH_TOKEN:-}"
  if [ -z "$token" ]; then
    echo "IBS_GH_TOKEN not set — skipping GitHub Release asset upload."
    notify "IBS v2 ARTIFACT READY" "no-upload sha=$sha size=$size"
    return 0
  fi
  section "Publishing ${APK_NAME} to GitHub Release ${RELEASE_TAG}"
  local rel_id
  rel_id="$(python3 - "$token" "$RELEASE_TAG" <<'PY'
import json, sys, urllib.request, urllib.error
token, tag = sys.argv[1], sys.argv[2]
repo = "shadow12145s/indian-bus-simulator-online"
hdrs = {"Authorization": f"Bearer {token}", "Accept": "application/vnd.github+json", "Content-Type": "application/json"}
try:
    req = urllib.request.Request(f"https://api.github.com/repos/{repo}/releases/tags/{tag}", headers=hdrs)
    data = json.loads(urllib.request.urlopen(req, timeout=20).read().decode())
    print(data["id"])
except urllib.error.HTTPError as e:
    if e.code != 404:
        raise
    body = json.dumps({
        "tag_name": tag,
        "name": f"Indian Bus Simulator Online {tag} — T4 GPU HD Edition",
        "body": "Built on Google Colab T4 GPU. Includes 2K PBR texture pack, 4K atmospheric HDRI sky panoramas, 44.1 kHz stereo audio & original Indian music, wet-road/water/mist/wind shaders, Ultra preset, and 3 new extended routes & stops.",
        "draft": False,
        "prerelease": False
    }).encode()
    req = urllib.request.Request(f"https://api.github.com/repos/{repo}/releases", data=body, headers=hdrs, method="POST")
    data = json.loads(urllib.request.urlopen(req, timeout=20).read().decode())
    print(data["id"])
PY
)"
  local upload_url="https://uploads.github.com/repos/shadow12145s/indian-bus-simulator-online/releases/${rel_id}/assets?name=${APK_NAME}"
  local http_code
  http_code="$(curl -fsSL --max-time 600 -w '%{http_code}' -o /content/ibs-release-asset.json \
    -H "Authorization: Bearer $token" \
    -H "Content-Type: application/octet-stream" \
    --data-binary "@$f" \
    "$upload_url" 2>/dev/null || true)"
  if [ "$http_code" = "201" ]; then
    local asset_url
    asset_url="$(python3 -c "import json;print(json.load(open('/content/ibs-release-asset.json'))['browser_download_url'])" 2>/dev/null || echo "")"
    echo "IBS_ARTIFACT_URL=$asset_url"
    notify "IBS v3.1 ARTIFACT READY" "URL=$asset_url"$'\n'"SHA256=$sha"$'\n'"SIZE=$size"
  else
    echo "Upload HTTP $http_code"
    cat /content/ibs-release-asset.json 2>/dev/null || true
    notify "IBS v3.1 ARTIFACT READY" "upload-failed http=$http_code sha=$sha size=$size"
  fi
  # Also upload Web bundle, Playwright QA JSON, and browser screenshots to the same release
  for pair in \
    "$REPO_DIR/build/${WEB_ZIP_NAME}:${WEB_ZIP_NAME}:application/zip" \
    "$REPO_DIR/build/web_qa_report.json:web_qa_report.json:application/json" \
    "$REPO_DIR/build/qa/qa_01_loading.png:qa_01_loading.png:image/png" \
    "$REPO_DIR/build/qa/qa_02_menu.png:qa_02_menu.png:image/png" \
    "$REPO_DIR/build/qa/qa_03_interactive.png:qa_03_interactive.png:image/png"; do
    IFS=: read -r apath aname act <<< "$pair"
    if [ -f "$apath" ]; then
      code="$(curl -sS --max-time 300 -w '%{http_code}' -o /dev/null \
        -H "Authorization: Bearer $token" \
        -H "Content-Type: $act" \
        --data-binary "@$apath" \
        "https://uploads.github.com/repos/shadow12145s/indian-bus-simulator-online/releases/${rel_id}/assets?name=${aname}" || true)"
      echo "UPLOAD $aname HTTP=$code"
    fi
  done
}

main() {
  trap 'on_error $LINENO' ERR
  pkill -f 'tests/test_runner.tscn' 2>/dev/null || true
  pkill -f 'dedicated_server.tscn' 2>/dev/null || true
  pkill -f -- '--export-release' 2>/dev/null || true
  section "Pipeline start v2.0 $(date -u +%FT%TZ)"
  check_gpu
  if [ "$ACTION" = "bake" ]; then
    bake_assets
    return 0
  fi
  setup_godot
  if [ "$ACTION" = "setup" ]; then return 0; fi
  setup_templates
  setup_android
  write_editor_settings
  if [ "$ACTION" = "full" ] || [ "$ACTION" = "export" ]; then
    prepare_brand_icons
    notify "IBS v3.1" "Phase: baking HD assets on T4 GPU"
    bake_assets
  fi
  if [ "$ACTION" = "full" ] || [ "$ACTION" = "test" ]; then
    prepare_brand_icons
    notify "IBS v3.1" "Phase: Godot import + precheck + tests"
    run_import
    run_precheck
    run_tests
  fi
  if [ "$ACTION" = "full" ] || [ "$ACTION" = "export" ]; then
    notify "IBS v3.1" "Phase: exporting Web build + browser QA"
    run_web_export_and_qa
    notify "IBS v3.1" "Phase: exporting signed Android APK"
    run_import
    run_export
    publish_artifact
  fi
  section "DONE (${ACTION})"
  notify "IBS v3 PIPELINE DONE" "action=${ACTION} status=success"
  publish_log "action=${ACTION} status=success"
}

main "$@"
