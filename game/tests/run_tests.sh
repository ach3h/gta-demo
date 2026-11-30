#!/usr/bin/env bash
# One-shot self test: import -> strict lint (warnings = errors) -> boot main scene -> smoke test.
# Usage: tests/run_tests.sh [godot_binary]       (default: $GODOT or ~/.local/bin/godot)
set -u
GODOT="${1:-${GODOT:-$HOME/.local/bin/godot}}"
cd "$(dirname "$0")/.."
FAIL=0
echo "### Godot: $("$GODOT" --version)"
echo "### 1/4 import"
"$GODOT" --headless --path . --import >/tmp/gta_import.log 2>&1
grep -E "SCRIPT ERROR|^ERROR" /tmp/gta_import.log | grep -v "gta_ui_font.otf" && FAIL=1 || echo "import OK"
echo "### 2/4 strict lint"
tests/lint_warnings.sh "$GODOT" || FAIL=1
echo "### 3/4 boot main scene (600 frames headless)"
"$GODOT" --headless --path . --quit-after 600 >/tmp/gta_boot.log 2>&1
if grep -E "SCRIPT ERROR|ERROR:|WARNING:" /tmp/gta_boot.log; then FAIL=1; else echo "boot OK (no errors/warnings)"; fi
echo "### 4/4 smoke test"
"$GODOT" --headless --path . -s res://tests/smoke_test.gd >/tmp/gta_smoke.log 2>&1
SMOKE=$?
cat /tmp/gta_smoke.log
if [ $SMOKE -ne 0 ] || grep -qE "SCRIPT ERROR|ERROR:|WARNING:" /tmp/gta_smoke.log; then FAIL=1; fi
echo
[ $FAIL -eq 0 ] && echo "##### ALL SELF TESTS PASSED #####" || echo "##### SELF TESTS FAILED #####"
exit $FAIL
