#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="${ROOT_DIR}/dist"
BUILD_ROOT="${AIRDECK_BUILD_ROOT:-/tmp/airdeck-build}"
UNIVERSAL=false
VERSION="${AIRDECK_VERSION:-1.1.0}"
BUILD_NUMBER="${AIRDECK_BUILD:-}"

for arg in "$@"; do
  case "$arg" in
    --universal) UNIVERSAL=true ;;
    *) ;;
  esac
done

export CLANG_MODULE_CACHE_PATH="${BUILD_ROOT}/clang-cache"
export TMPDIR="/tmp"

mkdir -p "${DIST_DIR}" "${BUILD_ROOT}"

echo "==> Building AirDeck macOS (${VERSION}, universal=${UNIVERSAL})"

APP_DIR="${DIST_DIR}/AirDeck.app"
rm -rf "${APP_DIR}"
mkdir -p "${APP_DIR}/Contents/MacOS" "${APP_DIR}/Contents/Resources"

if [ "${UNIVERSAL}" = true ]; then
  swift build -c release --disable-sandbox --arch arm64 --arch x86_64 \
    --package-path "${ROOT_DIR}/macOS" \
    --scratch-path "${BUILD_ROOT}/macos-universal" \
    --cache-path "${BUILD_ROOT}/cache"
  BIN_PATH="$(swift build -c release --disable-sandbox --arch arm64 --arch x86_64 \
    --package-path "${ROOT_DIR}/macOS" \
    --scratch-path "${BUILD_ROOT}/macos-universal" \
    --cache-path "${BUILD_ROOT}/cache" \
    --show-bin-path)/AirDeckMac"
else
  swift build -c release --disable-sandbox \
    --package-path "${ROOT_DIR}/macOS" \
    --scratch-path "${BUILD_ROOT}/macos-release" \
    --cache-path "${BUILD_ROOT}/cache"
  BIN_PATH="$(swift build -c release --disable-sandbox \
    --package-path "${ROOT_DIR}/macOS" \
    --scratch-path "${BUILD_ROOT}/macos-release" \
    --cache-path "${BUILD_ROOT}/cache" \
    --show-bin-path)/AirDeckMac"
fi

if [ ! -f "${BIN_PATH}" ]; then
  BIN_PATH="$(find "${BUILD_ROOT}" -type f -perm +111 -name AirDeckMac ! -path "*.dSYM*" | head -n 1)"
fi

echo "==> Packaging binary: ${BIN_PATH}"
cp "${BIN_PATH}" "${APP_DIR}/Contents/MacOS/AirDeck"
chmod +x "${APP_DIR}/Contents/MacOS/AirDeck"

cp "${ROOT_DIR}/macOS/Resources/Info.plist" "${APP_DIR}/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "${APP_DIR}/Contents/Info.plist"
if [ -n "${BUILD_NUMBER}" ]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${BUILD_NUMBER}" "${APP_DIR}/Contents/Info.plist"
fi

if [ -f "${ROOT_DIR}/macOS/Resources/AppIcon.icns" ]; then
  cp "${ROOT_DIR}/macOS/Resources/AppIcon.icns" "${APP_DIR}/Contents/Resources/AppIcon.icns"
fi

echo "==> Ad-hoc code signing AirDeck.app"
codesign --force --deep --sign - "${APP_DIR}"
codesign --verify --deep --strict "${APP_DIR}"

echo "==> Creating AirDeck-macOS.zip"
rm -f "${DIST_DIR}/AirDeck-macOS.zip"
ditto -c -k --sequesterRsrc --keepParent "${APP_DIR}" "${DIST_DIR}/AirDeck-macOS.zip"

if [ "${SKIP_DMG:-0}" != "1" ]; then
  echo "==> Creating AirDeck-macOS.dmg"
  DMG_STAGING="${BUILD_ROOT}/dmg-staging"
  rm -rf "${DMG_STAGING}" "${DIST_DIR}/AirDeck-macOS.dmg"
  mkdir -p "${DMG_STAGING}"
  cp -R "${APP_DIR}" "${DMG_STAGING}/AirDeck.app"
  ln -s /Applications "${DMG_STAGING}/Applications"

  for attempt in 1 2 3; do
    if hdiutil create \
      -volname "AirDeck" \
      -srcfolder "${DMG_STAGING}" \
      -ov \
      -format UDZO \
      "${DIST_DIR}/AirDeck-macOS.dmg"; then
      break
    fi
    if [ "${attempt}" -eq 3 ]; then
      echo "error: hdiutil failed after 3 attempts" >&2
      rm -rf "${DMG_STAGING}"
      exit 1
    fi
    sleep 2
  done

  rm -rf "${DMG_STAGING}"
fi

echo "==> Done! Artifacts:"
ls -lh "${DIST_DIR}"
