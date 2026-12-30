#!/bin/bash
# Builds the app and runs its tests on one or more simulators at the same time.
#
#   Tools/test.sh [all|unit|walk|<letters>...]
#
# all: the unit tests and every walk-through (the default). unit, walk: one of
# them. Anything else runs the walk-throughs whose class or name has those letters.
#
#   SIMS     simulators, by name or id, with commas between (iPhone 17e)
#   REPEAT   how often to run each test (1)
#   BUILD    where the build and the logs go (.build/tests)
#   NOBUILD  1 runs what was built last
#
# Tests at the largest text size have LargestText in their name and are left out.
# Ends with 0 when every test asked for ran and passed.
set -uo pipefail
cd "$(dirname "$0")/.."
SIMS=${SIMS:-iPhone 17e}; REPEAT=${REPEAT:-1}; BUILD=${BUILD:-.build/tests}
mkdir -p "$BUILD"; BUILD=$(cd "$BUILD" && pwd)
[ $# = 0 ] && set -- all

IFS=, read -ra names <<< "$SIMS"
ids=()
for name in "${names[@]}"; do
    id=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
wanted = sys.argv[1].strip()
print(next((d["udid"] for ds in json.load(sys.stdin)["devices"].values() for d in ds if wanted in (d["name"], d["udid"])), ""))' "$name")
    [ -z "$id" ] && { echo "No simulator is called $name"; exit 2; }
    ids+=("$id")
done

if [ "${NOBUILD:-0}" != 1 ]; then
    xcodebuild -scheme PencilMarks -destination 'generic/platform=iOS Simulator' -derivedDataPath "$BUILD/build" \
        build-for-testing > "$BUILD/build.log" 2>&1 || { grep "error:" "$BUILD/build.log" | sort -u; echo "The build failed: $BUILD/build.log"; exit 1; }
fi

# One list of tests for each simulator, of about the same length by the times of earlier runs.
rm -f "$BUILD"/part*
python3 - "$BUILD" "${#ids[@]}" "$@" <<'P' || exit 2
import glob, json, os, re, sys
build, count, wanted = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
times = json.load(open(build + "/times.json")) if os.path.exists(build + "/times.json") else {}
tests = ["PencilMarksTests"] if {"all", "unit"} & set(wanted) else []
letters = [w for w in wanted if w not in ("all", "unit", "walk")]
for path in glob.glob("PencilMarksUITests/*Tests.swift"):
    text = open(path).read()
    kind = re.search(r"class (\w+): XCTestCase", text).group(1)
    for name in re.findall(r"^    func (test\w+)", text, re.M):
        test = f"PencilMarksUITests/{kind}/{name}"
        if "LargestText" not in test and ({"all", "walk"} & set(wanted) or any(w in test for w in letters)):
            tests.append(test)
if not tests: sys.exit("No test has " + " or ".join(wanted))
parts = [[0, []] for _ in range(count)]
for test in sorted(tests, key=lambda t: (-times.get(t, 30), t)):
    part = min(parts, key=lambda p: p[0])
    part[0] += times.get(test, 30)
    part[1].append(test)
for number, (_, part) in enumerate(parts):
    if part: open(f"{build}/part{number}", "w").write("\n".join(part) + "\n")
P

run() { # simulator, number: a build of its own, as two runs can't share one
    local booted=0 dir="$BUILD/products$2"
    rm -rf "$dir"; cp -Rc "$BUILD/build/Build/Products" "$dir"
    xcrun simctl boot "$1" 2> /dev/null && booted=1
    local status=0 runs; runs=$(ls "$dir"/*.xctestrun | head -1)
    : > "$BUILD/part$2.log"
    # -test-iterations repeats walk-throughs only, so the unit tests are started again.
    if grep -qx PencilMarksTests "$BUILD/part$2"; then
        for _ in $(seq "$REPEAT"); do
            xcodebuild test-without-building -xctestrun "$runs" -destination "id=$1" \
                -only-testing:PencilMarksTests >> "$BUILD/part$2.log" 2>&1 || status=1
        done
    fi
    local walks; walks=$(grep -vx PencilMarksTests "$BUILD/part$2" | sed 's/^/-only-testing:/')
    local again=(); [ "$REPEAT" -gt 1 ] && again=(-test-iterations "$REPEAT")
    if [ -n "$walks" ]; then
        xcodebuild test-without-building -xctestrun "$runs" -destination "id=$1" \
            ${again[@]+"${again[@]}"} $walks >> "$BUILD/part$2.log" 2>&1 || status=1
    fi
    echo $status > "$BUILD/part$2.exit"
    [ $booted = 1 ] && xcrun simctl shutdown "$1"
}
for i in "${!ids[@]}"; do [ -f "$BUILD/part$i" ] && run "${ids[$i]}" "$i" & done
wait

python3 - "$BUILD" "$REPEAT" <<'P'
import glob, json, os, re, sys
build, repeat = sys.argv[1], int(sys.argv[2])
kept = build + "/times.json"
times = json.load(open(kept)) if os.path.exists(kept) else {}
bad, ran, asked = [], 0, 0
for path in sorted(glob.glob(build + "/part?")):
    text = open(path + ".log", errors="replace").read()
    results = re.findall(r"Test Case '-\[(\w+)\.(\w+) (\w+)\]' (passed|failed) \(([\d.]+) seconds\)", text)
    for target, kind, name, result, seconds in results:
        times[f"{target}/{kind}/{name}"] = float(seconds)
        ran += result == "passed"
        if result == "failed": bad.append(f"FAILED {kind}.{name}")
    bad += sorted(set(re.findall(r"\w+\.swift:\d+: error: .*|✘ Test .* recorded an issue .*", text)))
    walks = [t for t in open(path).read().split() if t != "PencilMarksTests"]
    asked += len(walks) * repeat
    seen = {f"{target}/{kind}/{name}" for target, kind, name, _, _ in results}
    bad += [f"NEVER RAN {t}" for t in walks if t not in seen]
    if "PencilMarksTests\n" in open(path).read():
        ends = re.findall(r"Test run with (\d+) tests.* (passed|failed) after ([\d.]+)", text)
        if ends: times["PencilMarksTests"] = float(ends[-1][2])
        print(*(f"Unit tests: {n}, {how}" for n, how, _ in ends), sep="\n")
        if len(ends) < repeat: bad.append(f"The unit tests ended {len(ends)} of {repeat} times")
    if open(path + ".exit").read().strip() != "0": bad.append(f"See {path}.log")
json.dump(times, open(kept, "w"), indent=1, sort_keys=True)
if asked: print(f"Walk-throughs: {ran} of {asked} passed")
print(*(b[:600] for b in bad), sep="\n")
sys.exit(bool(bad) or ran < asked)
P
