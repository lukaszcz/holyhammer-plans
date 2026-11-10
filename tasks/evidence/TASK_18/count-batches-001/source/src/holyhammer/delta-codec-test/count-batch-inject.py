"""Existing-harness admission, cleanup and exact IRQ-cut probes."""
from pathlib import Path
import sys

stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent


def append(path, extra):
    text = path.read_text()
    assert text.endswith('end\n')
    path.write_text(text[:-4] + extra + '\nend\n')


p = stage / 'hhLearnDelta.sml'
s = p.read_text()
anchor = '  type numeric_batches ='
assert s.count(anchor) == 1
s = s.replace(anchor, '''  val test_batch_make_probe=ref(fn()=>())
  val test_batch_step_probe=ref(fn()=>())
  val test_batch_trace=ref(NONE:int list ref option)
  val test_batch_admitted=ref 0
  val test_disable_count_batches=ref false
''' + anchor)
anchor = '            val batch_eligible = direct_ids andalso'
assert s.count(anchor) == 1
s = s.replace(anchor, '''            val batch_eligible =
              not(!test_disable_count_batches) andalso
              not(!test_ordinary_counts) andalso not(!test_persistent_df)
              andalso !test_uniform_enabled andalso not(!test_counter_tree)
              andalso direct_ids andalso''')
anchor = '          (fn _=>NumericBatchOwner\n'
assert s.count(anchor) == 1
s = s.replace(anchor, '''          (fn _=>((!test_batch_make_probe)();
            NumericBatchOwner
''')
# Parenthesize the complete maker sequence; production shape stays unchanged.
anchor = 'heap=Array.array(width,0),charge=IntInf.toInt amount})) ()'
assert s.count(anchor) == 1
s = s.replace(anchor,
    'heap=Array.array(width,0),charge=IntInf.toInt amount}))) ()')
anchor = '      in case built of Exn.Res value=>counter:=value\n'
assert s.count(anchor) == 1
s = s.replace(anchor, '''      in case built of Exn.Res value=>(counter:=value;
          test_batch_admitted:= !test_batch_admitted+1;
          test_active_numeric_live:= !test_active_numeric_live+
            IntInf.toInt amount)
''')
anchor = 'fun restore_charge n = let val _ = test_record_df ("debit",n)'
assert s.count(anchor) == 1
s = s.replace(anchor, '''fun restore_charge n = let
      val _=(case !test_batch_trace of NONE=>()
        | SOME events=>events:=n:: !events)
      val _=(!test_batch_step_probe)()
      val _=test_record_df ("debit",n)''')
# This existing helper promises to exercise the Uniform implementation.
# Preserve every original assertion; Batch has separate positive parity tests.
a = s.index('fun test_uniform_mode enabled action =')
b = s.index('fun test_counter_collisions', a)
fragment = s[a:b]
old = '!Codec.test_uniform_promoted)'
assert fragment.count(old) == 1
fragment = fragment.replace(old,
    '!Codec.test_uniform_promoted,!Codec.test_disable_count_batches)')
old = '      val _=Codec.test_uniform_enabled:=enabled'
assert fragment.count(old) == 2
fragment = fragment.replace(old,
    '      val _=Codec.test_disable_count_batches:=true\n' + old, 1)
fragment = fragment.replace('val (enabled,created,promoted)=old',
    'val (enabled,created,promoted,disabled)=old\n' +
    '      val _=Codec.test_disable_count_batches:=disabled')
s = s[:a] + fragment + s[b:]
p.write_text(s)
append(p, (here / 'count-batch-fixture.sml').read_text())
append(stage / 'hhLearnDelta.sig', '''
  val test_count_batches_merge : observation -> bool
  val test_count_batches_admission : context -> observation -> bool
  val test_count_batches_faults : observation -> bool
  val test_count_batches_mode : bool -> int -> (unit -> 'a) ->
    'a Exn.result * int list * int * bool
''')
append(stage / 'selftest.sml', (here / 'count-batch-selftest.sml').read_text())
