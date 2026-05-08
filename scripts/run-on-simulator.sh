#!/usr/bin/env bash
set -euo pipefail

# Builds NewBudgetApp for Simulator, boots a named device if needed, installs, and launches.
#
# Default **build** uses `-destination 'generic/platform=iOS Simulator'` so `xcodebuild` does not need
# CoreSimulator during the build (helps CI / headless / broken Sim services).
#
# Usage:
#   ./scripts/run-on-simulator.sh
#   SIMULATOR_NAME="iPhone 17 Pro" ./scripts/run-on-simulator.sh
#   BUILD_DESTINATION='platform=iOS Simulator,name=iPhone 17' ./scripts/run-on-simulator.sh

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

SCHEME="NewBudgetApp"
PROJECT="${ROOT}/NewBudgetApp.xcodeproj"
BUNDLE_ID="com.isaak.NewBudgetApp.NewBudgetApp"
DERIVED="${ROOT}/build/SimRun"
APP_PATH="${DERIVED}/Build/Products/Debug-iphonesimulator/NewBudgetApp.app"

SIMULATOR_NAME="${SIMULATOR_NAME:-iPhone 17}"
BUILD_DESTINATION="${BUILD_DESTINATION:-generic/platform=iOS Simulator}"

echo "==> Building ${SCHEME} for ${BUILD_DESTINATION}…"
xcodebuild \
  -scheme "${SCHEME}" \
  -project "${PROJECT}" \
  -configuration Debug \
  -destination "${BUILD_DESTINATION}" \
  -derivedDataPath "${DERIVED}" \
  build

if [[ ! -d "${APP_PATH}" ]]; then
  echo "Build failed: missing ${APP_PATH}" >&2
  exit 1
fi

UDID="$(xcrun simctl list devices available | grep -E "^\s+${SIMULATOR_NAME} \(" | head -1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')"
if [[ -z "${UDID}" ]]; then
  echo "No simulator named '${SIMULATOR_NAME}'. Try: xcrun simctl list devices available" >&2
  exit 1
fi

echo "==> Booting ${SIMULATOR_NAME} (${UDID})…"
xcrun simctl boot "${UDID}" 2>/dev/null || true
open -a Simulator

echo "==> Installing app…"
xcrun simctl install "${UDID}" "${APP_PATH}"

echo "==> Launching ${BUNDLE_ID}…"
xcrun simctl launch "${UDID}" "${BUNDLE_ID}"

echo "Done. If the Simulator was already open, switch to the booted device from the Window menu if needed."
