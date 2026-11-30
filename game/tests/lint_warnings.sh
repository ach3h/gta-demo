#!/usr/bin/env bash
# Static GDScript check that also fails on *warnings*.
# Copies the project to a temp dir, promotes every default GDScript warning to an error
# and runs `--check-only` on each script. Usage: tests/lint_warnings.sh [godot_binary]
set -u
GODOT="${1:-${GODOT:-$HOME/.local/bin/godot}}"
SRC="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d /tmp/gta-lint.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT
tar -C "$SRC" --exclude=.godot -cf - . | tar -C "$TMP" -xf -
WARNINGS="unassigned_variable unassigned_variable_op_assign unused_variable unused_local_constant
unused_private_class_variable unused_parameter unused_signal shadowed_variable shadowed_variable_base_class
shadowed_global_identifier unreachable_code unreachable_pattern standalone_expression standalone_ternary
incompatible_ternary static_called_on_instance redundant_static_unload redundant_await assert_always_true
assert_always_false integer_division narrowing_conversion int_as_enum_without_cast int_as_enum_without_match
enum_variable_without_default empty_file deprecated_keyword confusable_identifier confusable_local_declaration
confusable_local_usage confusable_capture_reassignment inference_on_variant native_method_override
get_node_default_without_onready onready_with_export"
{
  echo ""
  echo "[debug]"
  echo ""
  for w in $WARNINGS; do echo "gdscript/warnings/$w=2"; done
} > "$TMP/lint_settings.txt"
# merge: drop our [debug] section from the copy then append the strict one
python3 - "$TMP/project.godot" "$TMP/lint_settings.txt" <<'PY'
import sys, re
p, extra = sys.argv[1], open(sys.argv[2]).read()
s = open(p).read()
s = re.sub(r"\n\[debug\]\n(?:(?!\n\[).)*", "\n", s, flags=re.S)
open(p, "w").write(s + extra)
PY
"$GODOT" --headless --path "$TMP" --import >/dev/null 2>&1
FAIL=0
COUNT=0
while IFS= read -r f; do
  COUNT=$((COUNT+1))
  OUT="$("$GODOT" --headless --path "$TMP" --check-only -s "res://$f" 2>&1 | grep -vE '^Godot Engine|^\s*$')"
  if [ -n "$OUT" ]; then
    echo "--- $f"; echo "$OUT"; FAIL=1
  fi
done < <(cd "$TMP" && find scripts tests -name '*.gd' | sort)
if [ $FAIL -eq 0 ]; then echo "LINT OK: $COUNT scripts, 0 errors, 0 warnings"; else echo "LINT FAILED"; fi
exit $FAIL
