"""Hybrid count representation regressions in the existing codec harness."""
from pathlib import Path
import sys


def before_end(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'


stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent
p = stage / 'hhLearnDelta.sml'
p.write_text(before_end(p.read_text(),
    (here / 'count-frequency-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
names = ['shapes', 'updates', 'folds', 'interrupts', 'quota', 'save', 'resumed']
p.write_text(before_end(p.read_text(), ''.join(
    '  val test_count_frequency_' + n + ' : unit -> bool\n' for n in names) +
    '  val test_count_frequency_state_shapes : state -> int * int\n'))
p = stage / 'selftest.sml'
p.write_text(before_end(p.read_text(), '''
val _=check "count rows: structural freeze guard and exact values"
  (D.test_count_frequency_shapes())
val _=check "count rows: sparse updates, zero tombstones and negatives"
  (D.test_count_frequency_updates())
val _=check "count rows: ordered reentrant folds retry after interruption"
  (D.test_count_frequency_folds())
val _=check "count rows: every update debit IRQ preserves old snapshots"
  (D.test_count_frequency_interrupts())
val _=check "count rows: exact update work boundary matches ordinary trees"
  (D.test_count_frequency_quota())
val cf_ctx=v2c_context "v2-compat-target"
val cf_features=List.tabulate(80,fn i=>"count-frequency-"^Int.toString i)
val cf_first=v2c_obs cf_ctx D.Anonymous v2c_truth cf_features ["a"] "first"
val cf_second=v2c_obs cf_ctx D.Anonymous v2c_truth
  ("count-frequency-new"::tl cf_features) ["a"] "second"
val cf_tree=v2c_add cf_first (D.empty cf_ctx)
val cf_wire=PublicD.encode_snapshot v2c_first cf_tree
val cf_flat=PublicD.snapshot_projection(PublicD.decode_snapshot
  {context=cf_ctx,authority=v2c_second}cf_wire)
val cf_tree_next=v2c_add cf_second cf_tree
val cf_flat_next=v2c_add cf_second cf_flat
val cf_foreign=v2c_context "count-frequency-foreign"
val cf_tree_inactive= #state(D.recontext cf_foreign cf_tree_next)
val cf_flat_inactive= #state(D.recontext cf_foreign cf_flat_next)
val cf_tree_again= #state(D.recontext cf_ctx cf_tree_inactive)
val cf_flat_again= #state(D.recontext cf_ctx cf_flat_inactive)
val cf_round=PublicD.snapshot_projection(PublicD.decode_snapshot
  {context=cf_ctx,authority=v2c_second}
  (PublicD.encode_snapshot v2c_first cf_flat_next))
fun cf_rank state=let
  val model=hhNB.attach_count_rows v2c_baseline
    {documents=D.document_entries state,
     observations=D.observation_entries state,counts=D.count_rows state}
in hhNB.rank model {pool=["a","b"],
  goal_features=[(hash_string "count-frequency-1",1.0)],n=2}end
val _=check "count rows: public update, recontext, snapshot and NB parity"
  (D.test_count_frequency_state_shapes cf_tree=(1,0) andalso
   D.test_count_frequency_state_shapes cf_flat=(0,1) andalso
   D.test_count_frequency_state_shapes cf_flat_next=(0,1) andalso
   v2c_same_state cf_flat cf_tree andalso
   v2c_same_state cf_flat_next cf_tree_next andalso
   v2c_same_state cf_flat (D.snapshot_projection
     (PublicD.decode_snapshot {context=cf_ctx,authority=v2c_second}cf_wire))
   andalso v2c_same_state cf_flat_inactive cf_tree_inactive andalso
   #active(D.usage cf_flat_inactive)=0 andalso
   v2c_same_state cf_flat_again cf_tree_again andalso
   v2c_same_state cf_round cf_tree_next andalso
   v2c_same_state (v2c_add cf_second cf_flat_next) cf_tree_next andalso
   cf_rank cf_flat_next=cf_rank cf_tree_next)
'''))
for phase, function in [('save', 'save'), ('restart', 'resumed')]:
    p = stage / ('crc-' + phase + '-selftest.sml')
    s = p.read_text()
    marker = 'val _ = print "COMPACT_RESTART_' + (
        'SAVE' if phase == 'save' else 'LOAD') + '_DONE\\n"'
    assert s.count(marker) == 1
    extra = ('val _ = tprint "Flat integer count row ' + phase + '"\n'
             'val _ = if hhLearnDelta.test_count_frequency_' + function +
             ' () then OK () else die "flat count ' + phase + '"\n')
    p.write_text(s.replace(marker, extra + marker))
