#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IOS_DIR="${ROOT_DIR}/iOS"
DIST_DIR="${ROOT_DIR}/dist"
DERIVED_DIR="${ROOT_DIR}/build/ios-derived"
VERSION="${AIRDECK_VERSION:-1.1.0}"
BUILD_NUMBER="${AIRDECK_BUILD:-2}"

mkdir -p "${DIST_DIR}"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "error: xcodegen is required. Install with: brew install xcodegen" >&2
  exit 1
fi

echo "==> Generating AirDeck.xcodeproj with XcodeGen"
(cd "${IOS_DIR}" && xcodegen generate)

echo "==> Building AirDeck iOS (${VERSION}, unsigned device build)"
rm -rf "${DERIVED_DIR}"
xcodebuild \
  -project "${IOS_DIR}/AirDeck.xcodeproj" \
  -scheme AirDeck \
  -configuration Release \
  -sdk iphoneos \
  -destination "generic/platform=iOS" \
  -derivedDataPath "${DERIVED_DIR}" \
  MARKETING_VERSION="${VERSION}" \
  CURRENT_PROJECT_VERSION="${BUILD_NUMBER}" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

IOS_APP="${DERIVED_DIR}/Build/Products/Release-iphoneos/AirDeck.app"
if [ ! -d "${IOS_APP}" ]; then
  echo "error: Built iOS app not found at ${IOS_APP}" >&2
  exit 1
fi

echo "==> Packaging AirDeck-iOS-unsigned.ipa"
PAYLOAD_ROOT="${ROOT_DIR}/build/ipa-staging"
rm -rf "${PAYLOAD_ROOT}" "${DIST_DIR}/AirDeck-iOS-unsigned.ipa"
mkdir -p "${PAYLOAD_ROOT}/Payload"
cp -R "${IOS_APP}" "${PAYLOAD_ROOT}/Payload/AirDeck.app"

(cd "${PAYLOAD_ROOT}" && zip -r -y "${DIST_DIR}/AirDeck-iOS-unsigned.ipa" Payload >/dev/null)
rm -rf "${PAYLOAD_ROOT}"

echo "==> Done! Artifact:"
ls -lh "${DIST_DIR}/AirDeck-iOS-unsigned.ipa"
