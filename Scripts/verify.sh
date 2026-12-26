#!/bin/bash
# Use a cached Debug build locally. Push and release checks use a fresh Release build.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app/Contents/Developer ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
mode=fast
case "${1:-}" in
    --push|--full) mode="${1#--}"; shift ;;
esac
if [[ $# -gt 1 || ${1:-} == -* ]]; then
    echo "Usage: $0 [--push|--full] [Simulator-UDID]" >&2
    exit 64
fi
device=${1:-}
if [[ -z "$device" ]]; then
    device=$(xcrun simctl list devices booted -j | python3 -c '
import json,sys
phones = [d for ds in json.load(sys.stdin)["devices"].values() for d in ds if "iPhone" in d.get("deviceTypeIdentifier", "")]
if len(phones) != 1:
    sys.exit("Pass the Simulator UDID when multiple or no iPhones are booted")
print(phones[0]["udid"])')
fi
Scripts/check-core.sh --fuzz
results=$(mktemp -d "${TMPDIR:-/tmp}/KernCareFinder-review.XXXXXXXX")
echo "Test results in $results"
derived="$results/Build"
configuration=Release
selection=(-scheme KernCareFinder)
if [[ $mode != full ]]; then
    selection+=(-skip-testing:KernCareFinderUITests/KernCareFinderUITests/testPerformanceBudgets)
fi
if [[ $mode == fast ]]; then
    configuration=Debug
    derived="$HOME/Library/Caches/app-checks/DerivedData/KernCareFinder"
    selection+=(-skip-testing:KernCareFinderUITests/KernCareFinderUITests/testAccessibilityLargeText)
fi
export TEST_RUNNER_KERN_FUZZ_SEED="${KERN_FUZZ_SEED:-20261224}"
xcodebuild "${selection[@]}" -configuration "$configuration" -destination "platform=iOS Simulator,id=$device" \
    -parallel-testing-enabled NO -derivedDataPath "${REVIEW_DERIVED_DATA:-$derived}" -resultBundlePath "$results/app.xcresult" \
    ENABLE_TESTABILITY=YES ONLY_ACTIVE_ARCH=YES test
if [[ $mode != full ]]; then exit 0; fi
# Use Xcode's structured measurements. Do not accept missing samples or changed units.
xcrun xcresulttool get test-results metrics --path "$results/app.xcresult" > "$results/metrics.json"
python3 - "$results/metrics.json" <<'PY'
import json, math, sys
with open(sys.argv[1]) as source:
    tests = json.load(source)
metrics = [m for test in tests if test["testIdentifier"].endswith("/testPerformanceBudgets()")
           for run in test["testRuns"] for m in run["metrics"]]
for suffix, unit, budget in [(".physical_peak", "kB", 80000),
                             ("Scroll_DraggingAndDeceleration.duration", "s", 3.4)]:
    values = [x for m in metrics if m["identifier"].endswith(suffix) and m["unitOfMeasurement"] == unit
              for x in m["measurements"]]
    if len(values) < 2 or any(not math.isfinite(x) or x <= 0 for x in values):
        sys.exit(f"Missing or invalid {suffix} measurements in {unit}: {values}")
    print(f"{suffix} worst {max(values):.3f} {unit}, limit {budget} {unit}")
    if max(values) > budget:
        sys.exit(f"{suffix} exceeded its budget")
PY
