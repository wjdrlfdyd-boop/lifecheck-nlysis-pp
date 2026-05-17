#!/usr/bin/env bash
set -euo pipefail

# Build and export a Mac Catalyst .app from the LifeCheck Xcode project.
# Usage:
#   ./scripts/build-mac-app.sh [Debug|Release]

CONFIGURATION="${1:-Release}"
PROJECT="LifeCheck.xcodeproj"
SCHEME="LifeCheck"
DERIVED_DATA_DIR="${PWD}/build/DerivedData"
ARCHIVE_PATH="${PWD}/build/LifeCheck-mac.xcarchive"
EXPORT_DIR="${PWD}/build/export"
APP_PATH="${EXPORT_DIR}/LifeCheck.app"

if [[ "${CONFIGURATION}" != "Debug" && "${CONFIGURATION}" != "Release" ]]; then
  echo "[ERROR] configuration must be Debug or Release"
  exit 1
fi

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "[ERROR] xcodebuild not found. Run this on macOS with Xcode installed."
  exit 1
fi

rm -rf "${DERIVED_DATA_DIR}" "${ARCHIVE_PATH}" "${EXPORT_DIR}"
mkdir -p "${EXPORT_DIR}"

echo "[1/3] Archiving Mac Catalyst app..."
xcodebuild \
  -project "${PROJECT}" \
  -scheme "${SCHEME}" \
  -configuration "${CONFIGURATION}" \
  -destination 'platform=macOS,variant=Mac Catalyst' \
  -archivePath "${ARCHIVE_PATH}" \
  -derivedDataPath "${DERIVED_DATA_DIR}" \
  archive

echo "[2/3] Extracting .app from archive..."
ARCHIVED_APP="${ARCHIVE_PATH}/Products/Applications/LifeCheck.app"
if [[ ! -d "${ARCHIVED_APP}" ]]; then
  echo "[ERROR] Archived app not found: ${ARCHIVED_APP}"
  exit 1
fi
cp -R "${ARCHIVED_APP}" "${APP_PATH}"

echo "[3/3] Done"
echo "Built app: ${APP_PATH}"
echo "Open it with: open '${APP_PATH}'"
