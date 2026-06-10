#!/usr/bin/env bash
# Runs the module smoke tests with the Luau CLI (no Roblox needed).
#
# Usage: tests/run_tests.sh [path-to-luau]
# Get the Luau CLI from https://github.com/luau-lang/luau/releases
# (luau-ubuntu.zip / luau-macos.zip / luau-windows.zip).
set -euo pipefail

LUAU="${1:-luau}"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUNDLE="$(mktemp /tmp/bms_bundle.XXXXXX.lua)"
trap 'rm -f "$BUNDLE"' EXIT

{
	cat "$REPO_ROOT/tests/stubs.lua"
	for m in GameConfig InventoryModule PriceModule UpgradeModule \
	         WorkerModule VehicleModule GearModule MissionModule; do
		echo "__sources[\"$m\"] = function()"
		cat "$REPO_ROOT/src/ReplicatedStorage/Modules/$m.lua"
		echo "end"
	done
	cat "$REPO_ROOT/tests/tests.lua"
} > "$BUNDLE"

"$LUAU" "$BUNDLE"
