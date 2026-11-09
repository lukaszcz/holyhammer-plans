#!/bin/sh
# Exercise raw rebinding and a mutation during a mixed freshness check.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
source_dir=$(CDPATH= cd -- "$here/.." && pwd)
repo=$(CDPATH= cd -- "$source_dir/../.." && pwd)
HOLDIR=${HOLDIR:-$repo}
export HOLDIR
stage=$(mktemp -d "${TMPDIR:-/tmp}/hh-selection-namespace.XXXXXXXX")
cleanup () {
  if [ "${HH_SELECTION_KEEP:-0}" = 1 ]; then
    printf 'Retained selection stage: %s\n' "$stage"
  else
    rm -rf "$stage"
  fi
}
trap cleanup 0
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir "$stage/hammer" "$stage/scratch"
export HOL4_HAMMER_DIR="$stage/hammer" HOL4_SCRATCH="$stage/scratch"
cp "$source_dir/holyHammer.sig" "$source_dir/holyHammer.sml" \
   "$source_dir/hhMesh.sig" "$source_dir/hhMesh.sml" "$stage/"
cp "$here/selftest.sml" "$stage/NamespaceSelection.sml"
cp "$here/during-check.sml" "$stage/DuringCheck.sml"
cp "$repo/src/AI/machine_learning/mlThmData.sig" \
   "$repo/src/AI/machine_learning/mlThmData.sml" "$stage/"
# Run the actual namespace/fallback section without unrelated ML training.
python3 - "$repo/src/AI/machine_learning/selftest.sml" "$stage" <<'PY'
import pathlib, sys
source = pathlib.Path(sys.argv[1]).read_text()
anchor = '(* The malformed namespace binding is installed only at the end'
assert source.count(anchor) == 1
unit = 'open HolKernel boolLib\n' + source[source.index(anchor):]
pathlib.Path(sys.argv[2], 'NamespaceUnit.sml').write_text(unit)
PY
cat > "$stage/Holmakefile" <<MAKE
INCLUDES = $HOLDIR/src/holyhammer
holyHammer.uo: hhMesh.uo
NamespaceSelection.uo: holyHammer.uo
NamespaceUnit.uo: mlThmData.uo
MAKE
(cd "$stage" && "$HOLDIR/bin/Holmake" --holdir="$HOLDIR" \
  --holstate="$HOLDIR/bin/hol.state" --no_prereqs \
  holyHammer.uo NamespaceSelection.uo NamespaceUnit.uo &&
  "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=2048 run \
    "--holstate=$HOLDIR/bin/hol.state" NamespaceUnit.uo &&
  "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=2048 run \
    "--holstate=$HOLDIR/bin/hol.state" mlThmData.uo NamespaceSelection.uo)

# Inject counters/failure hooks only into a private checked capture copy.
cp "$stage/mlThmData.sml" "$stage/mlThmData-uninstrumented.sml"
python3 - "$stage/mlThmData.sml" <<'PY'
import pathlib, sys
path = pathlib.Path(sys.argv[1])
text = path.read_text()
text = ('''structure NamespaceMutationHook = struct
  val after_enumeration = ref (fn () => ())
  val captures = ref 0
  val classifications = ref 0
  val materializations = ref 0
  val enumerations = ref 0
end

''') + text
old = 'fun capture_namespace_checked () =\n  let\n'
assert text.count(old) == 1
text = text.replace(old, old +
    '    val _ = NamespaceMutationHook.captures :=\n'
    '      !NamespaceMutationHook.captures + 1\n')
old = 'thm_value_names before_values'
assert text.count(old) == 2
text = text.replace(old,
    '(NamespaceMutationHook.classifications :=\n'
    '             !NamespaceMutationHook.classifications + 1;\n'
    '           thm_value_names before_values)')
old = '    val theorems = materialize names\n'
assert text.count(old) == 1
text = text.replace(old,
    '    val _ = NamespaceMutationHook.materializations :=\n'
    '      !NamespaceMutationHook.materializations + 1\n' + old +
    '    val _ = (!NamespaceMutationHook.after_enumeration) ()\n')
for name in ['before_values', 'after_values']:
    old = '    val ' + name + ' = #allVal PolyML.globalNameSpace ()\n'
    assert text.count(old) == 1
    text = text.replace(old,
        '    val _ = NamespaceMutationHook.enumerations :=\n'
        '      !NamespaceMutationHook.enumerations + 1\n' + old)
path.write_text(text)
PY
(cd "$stage" && "$HOLDIR/bin/Holmake" --holdir="$HOLDIR" \
  --holstate="$HOLDIR/bin/hol.state" --no_prereqs \
  mlThmData.uo holyHammer.uo &&
  "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=2048 run \
    "--holstate=$HOLDIR/bin/hol.state" mlThmData.uo DuringCheck.sml)
