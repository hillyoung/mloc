#!/bin/zsh
set -euo pipefail

DEVICE="${MLOC_DEVICE:-00008120-00182D5134E2601E}"
BUNDLE_ID="top.hillyoung.mloc"
EXT_BUNDLE_ID="top.hillyoung.mloc.WlocTunnel"
DD="/tmp/mloc-dd"
APP="$DD/Build/Products/Debug-iphoneos/RoamControl.app"
ROOT="${0:A:h:h}"

case "${1:-}" in
  build)
    xcodebuild -project "$ROOT/RoamControl.xcodeproj" -scheme RoamControl \
      -destination "platform=iOS,id=$DEVICE" -derivedDataPath "$DD" \
      -allowProvisioningUpdates build
    ;;
  install)
    xcrun devicectl device install app --device "$DEVICE" "$APP"
    ;;
  run)
    xcrun devicectl device process launch --device "$DEVICE" "$BUNDLE_ID"
    ;;
  log)
    dest="${2:-/tmp/wloc-latest.log}"
    xcrun devicectl device copy from --device "$DEVICE" \
      --domain-type appDataContainer --domain-identifier "$EXT_BUNDLE_ID" \
      --source tmp/wloc-mitm.log --destination "$dest"
    ;;
  all)
    "$0" build
    "$0" install
    "$0" run
    ;;
  *)
    echo "usage: $0 {build|install|run|log [dest]|all}" >&2
    exit 2
    ;;
esac
