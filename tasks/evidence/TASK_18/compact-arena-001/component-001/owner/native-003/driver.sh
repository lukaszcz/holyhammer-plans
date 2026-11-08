#!/bin/sh
# The fixture authority is confined to an isolated build directory.
set -eu
here='/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-compact-arena/.agent-files/compact-arena-001/native-003/source/delta-codec-test'
source_dir=$(CDPATH= cd -- "$here/.." && pwd)
: "${HOLDIR:?set HOLDIR to a configured HOL installation}"
stage=$(mktemp -d "${TMPDIR:-/tmp}/hh-delta-codec-test.XXXXXXXX")
# A signal may leave a foreground child running; preserve its inputs.
on_signal () {
  trap - 0 HUP INT TERM
  printf 'Interrupted; retained test stage: %s\n' "$stage" >&2
  exit "$1"
}
trap 'python3 "/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-compact-arena/.agent-files/compact-arena-001/native-003/retain-stage.py" "$stage" "/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-compact-arena/.agent-files/compact-arena-001/native-003/stage" && rm -rf "$stage"' 0
trap 'on_signal 129' HUP
trap 'on_signal 130' INT
trap 'on_signal 143' TERM
cp "$source_dir/hhLearnDelta.sig" "$source_dir/hhLearnDelta.sml" "$stage/"
cp "$here/hhAuthority.sig" "$here/hhAuthority.sml" \
  "$here/selftest.sml" "$here/legacy-goal.sml" "$stage/"
# Inject a fixture-only callback precisely before an active count-cell charge.
python3 - "$stage/hhLearnDelta.sml" <<'PYCODE'
from pathlib import Path
import sys
p = Path(sys.argv[1])
s = p.read_text()
original_rows = '''  fun oracle_row_take wire stop position stage n =
    if n < 0 orelse n > stop - !position then raise Fail "truncated"
    else let val s = String.substring (wire,!position,n)
      val _ = test_row_event (stage ^ "-before")
      val _ = position := !position+n
      val _ = test_row_event (stage ^ "-after")
    in s end
  fun oracle_row_word wire stop position () =
    foldl (fn (c,n) => n*256+Char.ord c) 0
      (String.explode (oracle_row_take wire stop position "word" 4))
  fun oracle_row_number wire stop position u () =
    canonical_int (oracle_row_take wire stop position "number" (u ()))
'''
original_document = '''fun test_original_update_document amount
    (doc : document) (documents, df, ndocs) =
  let
    val old = case Redblackmap.peek (documents, #key doc) of
        NONE => 0 | SOME d => #active d
    val next = old + amount
    val change = if old = 0 andalso next > 0 then 1
      else if old > 0 andalso next = 0 then ~1 else 0
    val df' = if change = 0 then df else foldl
      (fn (f,t) => (test_record_df ("feature",f);
        (!test_df_probe) f; adjust change f t)) df (#features doc)
  in (dadd (#key doc) {document = doc, active = next} documents,
      df', ndocs + change) end
'''
anchor = 'fun add_with_count update '
assert s.count(anchor) == 1
s = s.replace(anchor,
  'val test_v2_probe = ref (fn (_ : string) => ())\n' +
  'val test_v2_evict_symbols = ref false\n' +
  'val test_v2_evictions = ref 0\n' +
  'val test_feature_hash_calls = ref 0\n' +
  'val test_feature_hash_probe = ref (fn () => ())\n' +
  'val test_plain_feature_hash = ref false\n' +
  'val test_premise_proofs = ref true\n' +
  'val test_active_probe = ref (fn () => ())\n'
  'val test_combined_probe = ref (fn () => ())\n'
  'val test_sequence_probe = ref (fn () => ())\n'
  'val test_classification_probe = ref (fn () => ())\n'
  'val test_ordinary_classification = ref false\n'
  'val test_ordinary_counts = ref false\n'
  'val test_persistent_membership = ref false\n'
  'val test_membership_probe = ref (fn () => ())\n'
  'val test_membership_visits = ref 0\n'
  'val test_membership_new = ref 0\n'
  'val test_active_payload_limit = ref (#payload_bytes limits)\n'
  'val test_count_cache_hits = ref 0\n'
  'val test_count_cache_misses = ref 0\n'
  'val test_rebound_cache = ref true\n'
  'val test_rebound_hits = ref 0\n'
  'val test_rebound_misses = ref 0\n'
  'val test_rebound_exact_calls = ref 0\n'
  'val test_rebound_limit = ref (#observations limits * 21)\n'
  'val test_rebound_probe = ref (fn (_ : string) => ())\n'
  'val test_persistent_df = ref false\n'
  'val test_df_probe = ref (fn (_ : int) => ())\n'
  'val test_df_trace = ref\n'
  '  (NONE : (string * int) list ref option)\n'
  'fun test_record_df item = case !test_df_trace of NONE => ()\n'
  '  | SOME events => events := item :: !events\n'
  'val test_legacy_rows = ref false\n'
  'val test_row_known = ref false\n'
  'val test_row_probe = ref (fn (_ : string * bool) => ())\n'
  'fun test_row_event stage = (!test_row_probe) (stage,!test_row_known)\n' +
  original_document + anchor)
anchor = 'if PolyML.pointerEq (context,ctx) then (NONE,ps)'
assert s.count(anchor) == 1
s = s.replace(anchor, 'if PolyML.pointerEq (context,ctx) then let\n'
  '                  val Observation {premises,...} = o1\n'
  '                  val reason = status context o1\n'
  '                  val original = (reason,if Option.isSome reason then []\n'
  '                    else effective context premises)\n'
  '                  val _ = if original=(NONE,ps) then ()\n'
  '                    else raise Fail "prepared classification differs"\n'
  '                  val _ = (!test_classification_probe) ()\n'
  '                in if !test_ordinary_classification then original\n'
  '                   else (NONE,ps) end')
anchor = 'fun bf s = let val prefix = Int.toString (size s) ^ ":"'
assert s.count(anchor) == 1
s = s.replace(anchor, anchor + '\n      val _ = (!test_sequence_probe) ()')
anchor = ('fun feature f = let\n'
          '                  val _ = (!codec_restore_step) 50')
assert s.count(anchor) == 1
s = s.replace(anchor, 'fun feature f = let\n'
  '                  val _ = (!test_active_probe) ()\n'
  '                  val _ = (!codec_restore_step) 50')
anchor = 'fun combined_goal _ _ text =\n        #combined goal_cache'
assert s.count(anchor) == 1
s = s.replace(anchor, 'fun combined_goal _ _ text =\n'
  '        ((!test_combined_probe) (); #combined goal_cache').replace(
  '#combined goal_cache compatibility now text\n',
  '#combined goal_cache compatibility now text)\n', 1)
anchor = 'fun goal_with_live live arities fuel descriptors active s = let'
assert s.count(anchor) == 1
s = s.replace(anchor, 'val test_active_goals = ref 0\n  ' + anchor +
  '\n    val _ = if active then test_active_goals := !test_active_goals + 1\n'
  '            else ()')
anchor = '  fun new_recipe_graph live arities fuel descriptors'
assert s.count(anchor) == 1
s = s.replace(anchor, '  val test_use_legacy_goal = ref false\n'
  '  val test_native_probe = ref (fn (_ : string) => ())\n'
  '  val test_type_builds = ref 0 and test_const_builds = ref 0\n'
  '  val test_type_hits = ref 0 and test_const_hits = ref 0\n'
  '  val test_type_stores = ref 0 and test_const_stores = ref 0\n'
  '  val test_type_debits = ref ([] : IntInf.int list)\n' + anchor)
anchor = 'val checked_here = case Array.sub (checked_premises,i) of\n' + \
  '                 SOME c => c=now | NONE => false'
assert s.count(anchor) == 1
s = s.replace(anchor,
  'val checked_here = !test_premise_proofs andalso\n' +
  '               (case Array.sub (checked_premises,i) of\n' +
  '                  SOME c => c=now | NONE => false)')
anchor = 'fun span_hash ({owner,start,len}:frame_span) = let'
assert s.count(anchor) == 1
s = s.replace(anchor, anchor +
  '\n    val _ = test_feature_hash_calls := !test_feature_hash_calls + 1' +
  '\n    val _ = (!test_feature_hash_probe) ()')
anchor = 'val feature_hash = new_feature_hash 65536 16777216'
assert s.count(anchor) == 1
s = s.replace(anchor, 'val feature_hash = if !test_plain_feature_hash then' +
  '\n      span_hash else new_feature_hash 65536 16777216')
def replace_once(anchor, value):
    global s
    assert s.count(anchor) == 1, anchor
    s = s.replace(anchor, value)
replace_once('  fun row_word wire stop position () = let',
  original_rows + '  fun row_word wire stop position () = let')
replace_once('val _ = position := i+4',
  'val _ = test_row_event "word-before"\n'
  '    val _ = position := i+4\n'
  '    val _ = test_row_event "word-after"')
replace_once('val _ = position := start+n',
  'val _ = test_row_event "number-before"\n'
  '    val _ = position := start+n\n'
  '    val _ = test_row_event "number-after"')
replace_once('val u = row_word wire stop p',
  'val u = if !test_legacy_rows then oracle_row_word wire stop p\n'
  '      else row_word wire stop p')
replace_once('val p = ref 0',
  'val p = ref 0\n    val _ = test_row_known := false')
replace_once('val number = row_number wire stop p u',
  'val number = if !test_legacy_rows then oracle_row_number wire stop p u\n'
  '      else row_number wire stop p u')
replace_once('val features = list_limit (#features limits) number',
  'val _ = test_row_known := Option.isSome (Array.sub (documents,key_id))\n'
  '      val features = list_limit (#features limits) number')
replace_once('fun rebound_id text = case Redblackmap.peek',
  'fun rebound_id text = let\n'
  '      val _ = test_rebound_exact_calls := !test_rebound_exact_calls+1\n'
  '    in case Redblackmap.peek')
replace_once('in n end\n    (* Call only after the document/premise caches',
  'in n end end\n    (* Call only after the document/premise caches')
replace_once('n < #observations limits * 21', 'n < !test_rebound_limit')
replace_once('(Vector.length strings,NONE : (string * int) option)',
  '(Vector.length strings,NONE : (string * int) option)\n'
  '    val _ = test_rebound_hits := 0\n'
  '    val _ = test_rebound_misses := 0\n'
  '    val _ = test_rebound_exact_calls := 0')
replace_once('fun checked_rebound_id (i,text) =\n'
  '      case Array.sub (rebound_source_ids,i) of',
  'fun checked_rebound_id (i,text) =\n'
  '      if !test_rebound_cache then (case Array.sub (rebound_source_ids,i) of')
replace_once('SOME (canonical,n) =>\n'
  '            if PolyML.pointerEq (canonical,text)',
  'SOME (canonical,n) =>\n'
  '            (test_rebound_hits := !test_rebound_hits+1;\n'
  '             (!test_rebound_probe) "hit";\n'
  '             if PolyML.pointerEq (canonical,text)')
replace_once('else raise CodecFailure (Internal "rebind cache target")',
  'else raise CodecFailure (Internal "rebind cache target"))')
replace_once('| NONE => let val n = rebound_id text\n',
  '| NONE => let\n'
  '            val _ = test_rebound_misses := !test_rebound_misses+1\n'
  '            val _ = (!test_rebound_probe) "miss"\n'
  '            val n = rebound_id text\n')
replace_once('in n end\n    fun str_ref ()',
  'in n end) else rebound_id text\n    fun str_ref ()')
replace_once('fun add_with_registration register update update_doc classify',
  'val test_observation_limit = ref (#observations limits)\n'
  'val test_payload_limit = ref (#payload_bytes limits)\n'
  'fun add_with_registration register update update_doc classify')
replace_once('bound (Redblackmap.numItems observations < #observations limits)',
  'bound (Redblackmap.numItems observations < !test_observation_limit)')
replace_once('val staged_by_source = Array.array (source_id_count,NONE)',
  'val staged_by_source = Array.array (source_id_count,NONE)\n'
  '            val _ = test_count_cache_hits := 0\n'
  '            val _ = test_count_cache_misses := 0')
replace_once('case Array.sub (staged_by_source,i) of\n'
  '                    SOME row => row',
  'case Array.sub (staged_by_source,i) of\n'
  '                    SOME row =>\n'
  '                      (test_count_cache_hits := !test_count_cache_hits+1; row)')
replace_once('val row = case Redblackmap.peek (!staged_counts,p) of',
  'val _ = test_count_cache_misses := !test_count_cache_misses+1\n'
  '                      val row = case Redblackmap.peek (!staged_counts,p) of')
replace_once('(batch_premises all_ps premises) (batch_counts indexed_ps ps)',
  '(if !test_persistent_membership then register_premises\n'
  '                 else batch_premises all_ps premises)\n'
  '                (if !test_ordinary_counts then update_counts\n'
  '                 else batch_counts indexed_ps ps)')
replace_once('bound (bytes + extra <= #payload_bytes limits)',
  'bound (bytes + extra <= !test_payload_limit)')
replace_once('val seen_premises = Array.array (rebound_id_count,false)',
  'val seen_premises = Array.array (rebound_id_count,false)\n'
  '            val _ = test_membership_visits := 0\n'
  '            val _ = test_membership_new := 0\n'
  '            val _ = test_payload_limit := !test_active_payload_limit')
replace_once('fun register ((i,p),bytes) =\n'
  '                if Array.sub (seen_premises,i) then bytes else',
  'fun register ((i,p),bytes) = let\n'
  '                val _ = test_membership_visits :=\n'
  '                  !test_membership_visits+1\n'
  '                val _ = (!test_membership_probe) ()\n'
  '              in if Array.sub (seen_premises,i) then bytes else')
replace_once('(Array.update (seen_premises,i,true); bytes + size (frame p))',
  '(test_membership_new := !test_membership_new+1;\n'
  '                   Array.update (seen_premises,i,true);\n'
  '                   bytes + size (frame p)) end')
replace_once('val provisional = foldl insert_active (empty ctx) selected',
  'val provisional = foldl insert_active (empty ctx) selected\n'
  '            val _ = test_payload_limit := #payload_bytes limits')
replace_once('val premise_ids = Redblackmap.fromOrderedList',
  'val premise_ids = if !test_persistent_membership then premise_ids else\n'
  '              Redblackmap.fromOrderedList')
replace_once('(update_document_with_df batch_df)\n'
  '                classified',
  '(if !test_persistent_df then test_original_update_document\n'
  '                 else update_document_with_df batch_df)\n'
  '                classified')
replace_once('premise_ids,ndocs,active,bytes,incidences,...} =\n'
  '              provisional',
  'premise_ids,counts=ordinary_counts,df=ordinary_df,\n'
  '                       ndocs,active,bytes,incidences,...} =\n'
  '              provisional')
replace_once('val counts = Redblackmap.fromOrderedList codec_string_compare\n'
  '              (map freeze (dlist (!staged_counts)))',
  'val counts = if !test_ordinary_counts then ordinary_counts else\n'
  '              Redblackmap.fromOrderedList codec_string_compare\n'
  '                (map freeze (dlist (!staged_counts)))')
replace_once('val df = Redblackmap.fromOrderedList Int.compare\n'
  '              (map (fn (f,n) => (f,!n)) (dlist (!staged_df)))',
  'val df = if !test_persistent_df then ordinary_df else\n'
  '              Redblackmap.fromOrderedList Int.compare\n'
  '                (map (fn (f,n) => (f,!n)) (dlist (!staged_df)))')
replace_once('fun document_feature f = let\n'
  '                val _ = (!codec_restore_step) 50',
  'fun document_feature f = let\n'
  '                val _ = test_record_df ("feature",f)\n'
  '                val _ = (!test_df_probe) f\n'
  '                val _ = (!codec_restore_step) 50')
replace_once('fun restore_charge n = if n >= 0',
  'fun restore_charge n = let val _ = test_record_df ("debit",n)\n'
  '      in if n >= 0')
replace_once('else raise CodecFailure (Resource "restore work")\n'
  '    fun insert (o1,s)',
  'else raise CodecFailure (Resource "restore work") end\n'
  '    fun insert (o1,s)')
replace_once('fun charge_type t = let val amount = type_work t in',
  'fun charge_type t = let val amount = type_work t\n'
  '      val _ = test_type_debits := amount :: !test_type_debits in')
replace_once('val id = case t of V (i,_) => i | T (i,_,_,_,_) => i',
  'val _ = test_type_hits := !test_type_hits+1\n'
  '      val id = case t of V (i,_) => i | T (i,_,_,_,_) => i')
replace_once('Type.mk_vartype n)',
  '((!test_native_probe) "type";\n'
  '              Type.mk_vartype n before test_type_builds := !test_type_builds+1))')
replace_once("Type.mk_thy_type {Thy=thy, Tyop=name, Args=args'})",
  '((!test_native_probe) "type";\n'
  "              Type.mk_thy_type {Thy=thy, Tyop=name, Args=args'}\n"
  '              before test_type_builds := !test_type_builds+1))')
replace_once('Term.mk_thy_const {Thy=thy,Name=name,Ty=hty})',
  '((!test_native_probe) "constant";\n'
  '        Term.mk_thy_const {Thy=thy,Name=name,Ty=hty}\n'
  '        before test_const_builds := !test_const_builds+1))')
replace_once('val _ = Array.update (native_types,id,SOME result)',
  'val _ = (!test_native_probe) "type-store"\n'
  '      val _ = Array.update (native_types,id,SOME result)\n'
  '      val _ = test_type_stores := !test_type_stores+1')
replace_once('    in () end\n    fun node (wire, i)',
  '      val _ = (!test_native_probe) "constant-check"\n'
  '      val _ = test_const_stores := !test_const_stores+1\n'
  '      val _ = test_const_hits := !test_const_hits+1\n'
  '    in () end\n    fun node (wire, i)')
# Private constructor allowance controls exist only in the fixture.
replace_once('  fun new_live_validation current private_limit',
  '  val test_live_limit = ref (NONE : IntInf.int option)\n'
  '  val test_live_selected = ref (0 : IntInf.int)\n'
  '  val test_live_step_probe = ref (fn () => ())\n'
  '  val test_live_instance = ref (NONE : live_validation option)\n'
  '  fun new_live_validation current private_limit')
replace_once('    val steps = ref (IntInf.max (0,private_limit))',
  '    val private_limit = case !test_live_limit of\n'
  '        NONE => private_limit | SOME limit => limit\n'
  '    val _ = test_live_selected := private_limit\n'
  '    val steps = ref (IntInf.max (0,private_limit))')
replace_once('    fun step () = if !steps > 0 then steps := !steps-1'
             ' else raise Bypass',
  '    fun step () = ((!test_live_step_probe) ();\n'
  '      if !steps > 0 then steps := !steps-1 else raise Bypass)')
replace_once('      (new_live_validation current private_limit'
             ' max_count max_bytes)',
  '      (new_live_validation current private_limit max_count max_bytes)\n'
  '    val _ = test_live_instance := live')
# Compile the corrected old implementation only into this isolated fixture.
oracle = """  fun oracle_nat s = case Int.fromString s of SOME n =>
      if n >= 0 andalso Int.toString n = s then n else raise Fail "integer"
    | NONE => raise Fail "integer"
  fun oracle_frames s = let
    val _ = spend_bytes (size s)
    val pos = ref 0
    fun decimal a b = let val digits = String.substring (s,a,b-a) in
      case Int.fromString digits of SOME n =>
        if n >= 0 andalso Int.toString n = digits then n
        else raise Fail "noncanonical frame length"
      | NONE => raise Fail "frame length" end
    fun one () = let
      val a = !pos
      fun colon i = if i >= size s then raise Fail "frame colon"
        else if String.sub (s,i) = #":" then i else colon (i+1)
      val b = colon a
      val n = decimal a b
      val _ = if n <= size s-b-1 then () else raise Fail "frame bounds"
      val _ = pos := b+1+n
    in String.substring (s,b+1,n) end
    fun loop xs = if !pos = size s then rev xs else loop (one ()::xs)
  in loop [] end
  fun oracle_fields tag s = case oracle_frames s of t::xs =>
        if same (t,tag) then xs else raise Fail "frame tag"
      | [] => raise Fail "empty frame"
"""
legacy = (p.parent / 'legacy-goal.sml').read_text()
legacy_anchor = '  fun legacy_goal arities fuel descriptors active s = let'
assert legacy.count(legacy_anchor) == 1
legacy = legacy.replace(legacy_anchor, legacy_anchor +
  '\n    val nat = oracle_nat and frames = oracle_frames\n'
  '    val fields = oracle_fields')
# The frozen owned document path is an independent allocation/debit oracle.
owned_document = ("  fun oracle_document goal_for active key compatibility "
  "schema subject features = let\n"
  """    val (subj, fs) = case fields "document" key of [c,s,u,f] =>
      if same (c,compatibility) andalso same (s,schema)
      then (u, fields "features" f)
      else raise Fail "document context" | _ => raise Fail "document shape"
    val _ = if ordered codec_string_compare fs andalso
               length fs <= #features limits
            then () else raise Fail "features"
    val actual = unique Int.compare (map hash_string fs)
    val _ = if actual = features then () else raise Fail "feature hashes"
    val _ = case (frames subj,subject) of
        (["anonymous",g],NONE) => goal_for compatibility active g
      | (["saved",s],SOME expected) =>
          if same (s,expected) then saved goal_for active compatibility s
          else raise Fail "saved subject"
      | _ => raise Fail "subject"
  in length fs end
""")
replace_once('  fun document goal_for ', owned_document +
  '  fun document goal_for ')
anchor = '  fun goal_with_live live arities fuel descriptors active s = let'
replace_once(anchor, oracle + legacy + anchor.replace('= let',
  '= if !test_use_legacy_goal then\n'
  '    legacy_goal arities fuel descriptors active s else let'))
# Each probe precedes the real following capture/certificate fence.
replace_once('fun neutral descriptor goal = let\n'
  '        val _ = check_current ()',
  'fun neutral descriptor goal = let\n'
  '        val _ = (!test_v2_probe) "neutral-before"\n'
  '        val _ = check_current ()')
replace_once('val _ = (#ordered graph) hs\n'
  '        val _ = #release_nodes view ids\n'
  '        val _ = check_current ()',
  'val _ = (#ordered graph) hs\n'
  '        val _ = #release_nodes view ids\n'
  '        val _ = (!test_v2_probe) "neutral-after"\n'
  '        val _ = check_current ()')
replace_once('fun live proof = let\n'
  '        val (goal,_) = inspect proof',
  'fun live proof = let\n'
  '        val (goal,_) = inspect proof\n'
  '        val _ = (!test_v2_probe) "live-before"\n'
  '        val _ = check_current ()')
replace_once('val _ = List.app activate ids\n'
  '        val _ = #release_nodes view ids\n'
  '        val _ = check_current ()',
  'val _ = List.app activate ids\n'
  '        val _ = #release_nodes view ids\n'
  '        val _ = (!test_v2_probe) "live-after"\n'
  '        val _ = check_current ()')
replace_once('PolyML.pointerEq(saved,scope) andalso i=expected then\n'
  '          check_current ()',
  'PolyML.pointerEq(saved,scope) andalso i=expected then\n'
  '          ((!test_v2_probe) "certificate-hit"; check_current ())')
replace_once('val loaded = restore_checked (#current proofs) ctx table\n'
  '      val _ = #current proofs ()',
  'val _ = (!test_v2_probe) "admission-before"\n'
  '      val loaded = restore_checked (#current proofs) ctx table\n'
  '      val _ = (!test_v2_probe) "admission-after"\n'
  '      val _ = #current proofs ()')
replace_once('(* Boundary before any private validation certificate exists. *)'
  '\n    val _ = current ()',
  '(* Boundary before any private validation certificate exists. *)\n'
  '    val _ = (!test_v2_probe) "preflight"\n'
  '    val _ = current ()')
# Fixture-only staged injection, after both actual owner/aggregate debits.
# The owner calls this on staged source; no product flag or API is added.
def inject_exact_index_steps(source):
    old = '''    fun step (Meter {work,aggregate,...}) () = let
      val Work {index,...} = !work
      val Work {index=total,...} = !aggregate
      val _ = spend_index (!work) 1
    in if PolyML.pointerEq(index,total) then ()
       else spend_index (!aggregate) 1 end'''
    new = '''    val test_exact_index_step_remaining = ref 0
    fun step (Meter {work,aggregate,...}) () = let
      val Work {index,...} = !work
      val Work {index=total,...} = !aggregate
      val _ = spend_index (!work) 1
      val _ = if PolyML.pointerEq(index,total) then ()
        else spend_index (!aggregate) 1
    in if !test_exact_index_step_remaining=1 then
         (test_exact_index_step_remaining := 0; raise Interrupt)
       else if !test_exact_index_step_remaining>1 then
         test_exact_index_step_remaining :=
           !test_exact_index_step_remaining-1
       else () end'''
    assert source.count(old) == 1, 'exact V2 meter step anchor'
    return source.replace(old, new)

# Force a real mandatory scratch request while an optional memo exists.
# It must evict the actual memo before activation and avoid storing into its
# released old array. No production callback or resource limit is changed.
replace_once('val _ = #activate graph i\n'
  '              val _ = check_current ()',
  'val _ = if !test_v2_evict_symbols andalso\n'
  '                Option.isSome (!symbols) then let\n'
  '                  val _ = test_v2_evict_symbols := false\n'
  '                  val V2Syntax.Meter {scratch,...} = meter\n'
  '                  val amount = V2Syntax.scratch_limit- !scratch+1\n'
  '                  val _ = V2Syntax.reserve meter amount\n'
  '                  val _ = if not (Option.isSome (!symbols)) andalso\n'
  '                    !symbol_charge=0 then () else\n'
  '                    raise Fail "forced symbol eviction did not clear"\n'
  '                  val _ = test_v2_evictions := !test_v2_evictions+1\n'
  '                in V2Syntax.release meter amount end else ()\n'
  '              val _ = #activate graph i\n'
  '              val _ = check_current ()')
s = inject_exact_index_steps(s)
p.write_text(s)
PYCODE
# The scan probes exist only in this isolated build and do not expose a
# production constructor or an unmetered codec entry point.
sed '$d' "$stage/hhLearnDelta.sig" > "$stage/scan.sig"
cat >> "$stage/scan.sig" <<'SML'
  val test_serialize_v2_numbers : unit -> bool
  val test_exact_index_hints : unit -> bool
  val test_exact_index_growth : unit -> bool
  val test_exact_index_collision : unit -> bool
  val test_exact_index_zero : unit -> bool
  val test_exact_index_suffix : unit -> bool
  val test_exact_index_eviction : unit -> bool
  val test_exact_index_interrupt : unit -> bool
  val test_v2_layout : string -> string list * string list
  val test_raw_refs_equivalence : string -> bool
  val test_raw_refs_bounds : string -> bool
  val test_raw_refs_prevalidation : string -> bool
  val test_compact_terms : string -> string -> bool
  val test_compact_materializer : string -> bool
  val test_compact_symbol_eviction : (unit -> 'a) -> 'a * int
  val test_v2_aggregate_limits : bool -> bool
  val test_scan_limit : int -> IntInf.int
  val test_scan_guard : int -> int -> int -> unit
  val test_scan_credit : int -> int list -> IntInf.int
  val test_scan_finish : int -> int -> unit
  val test_encode_general : hhAuthority.witness option -> state -> string
  val test_encode_mixed_owner : hhAuthority.witness option -> state ->
    string * string
  val test_decode_inner :
    {context : context, authority : hhAuthority.witness option} -> string ->
    state * state * int
  val test_project_general : stored -> state
  val test_set_active_probe : (unit -> unit) -> unit
  val test_set_restore_limit : int -> unit
  val test_goal_stats : unit -> int * int * int
  val test_without_premise_proofs : (unit -> 'a) -> 'a
  val test_dual_arity_rejects : bool -> bool
  val test_goal_budget_rejects : unit -> bool
  val test_set_combined_probe : (unit -> unit) -> unit
  val test_set_sequence_probe : (unit -> unit) -> unit
  val test_sequence : int -> string -> string list -> string
  val test_frames : bool -> int -> string -> string list
  val test_span_frame_parity : int -> string -> int -> int -> bool
  val test_span_bounds : unit -> bool
  type span_document_input =
    {key:string,compatibility:string,schema:string,subject:string option,
     features:int list}
  datatype span_document_result = SpanDocumentValue of int
    | SpanDocumentError of codec_error | SpanDocumentInterrupt
  val test_span_document : bool -> int -> int -> int -> int ->
    span_document_input -> span_document_result * int * int * int list *
      (string * bool * string) list
  val test_span_hash : string -> int -> int -> int
  val test_feature_document : bool -> int -> int -> int -> int ->
    span_document_input -> span_document_input ->
    span_document_result * int * int * int list *
      (string * bool * string) list
  val test_feature_hashes : {entries:int,bytes:int,budget:IntInf.int} ->
    (string * int * int) list -> int list * int
  val test_feature_hash_interrupt : unit -> bool
  val test_without_feature_hashes : (unit -> 'a) -> 'a
  val test_reset_feature_hash_calls : unit -> unit
  val test_feature_hash_calls_count : unit -> int
  val test_nat : bool -> string -> int
  val test_decimal_slice : bool -> string -> int -> int -> int
  val test_canonical_int : bool -> string -> int
  val test_active_goals : unit -> int
  val test_reset_active_goals : unit -> unit
  val test_neutral_arity_rejects : unit -> bool
  val test_compare : bool -> int -> int -> string * string -> order * int list
  val test_compare_recovery : bool -> string * string -> bool
  val test_atom_collisions : unit -> bool
  val test_key_collisions : unit -> bool
  val test_hash_charges : unit -> bool
  val test_ordinary_restore : (unit -> 'a) -> 'a
  val test_set_classification_probe : (unit -> unit) -> unit
  val test_ordinary_counts_restore : (unit -> 'a) -> 'a
  val test_count_cache_stats : unit -> int * int
  val test_set_observation_limit : int -> unit
  val test_persistent_membership_restore : (unit -> 'a) -> 'a
  val test_membership_limit : int -> (unit -> 'a) -> 'a
  val test_membership_ids : state -> string list
  val test_membership_stats : unit -> int * int
  val test_set_membership_probe : (unit -> unit) -> unit
  val test_uncached_rebound : (unit -> 'a) -> 'a
  val test_rebound_stats : unit -> int * int * int
  val test_set_rebound_limit : int -> unit
  val test_set_rebound_probe : (string -> unit) -> unit
  val test_persistent_df_restore : (unit -> 'a) -> 'a
  val test_trace_df_restore : (unit -> 'a) -> 'a * (string * int) list
  val test_set_df_probe : (int -> unit) -> unit
  datatype row_result = RowValue of int | RowError of codec_error | RowInterrupt
  val test_row_scalar :
    {legacy : bool, number : bool, wire : string, stop : int, initial : int} ->
    row_result * int
  val test_legacy_rows_restore : (unit -> 'a) -> 'a
  val test_set_row_probe : (string * bool -> unit) -> unit
  val test_native_goal : bool -> Abbrev.goal -> int * int * int * int * int * int
  val test_live_goals :
    {enabled:bool,entries:int,bytes:int,current:unit -> bool} -> string list ->
    {types:int,constants:int,type_checks:int,constant_checks:int,
     debits:IntInf.int list}
  val test_live_budget : IntInf.int -> (unit -> 'a) -> 'a
  val test_live_limits : IntInf.int * IntInf.int -> (unit -> 'a) -> 'a
  val test_live_debits : unit ->
    IntInf.int * IntInf.int * int * IntInf.int * int
  val test_live_step_probe : (unit -> unit) -> unit
  val test_live_past_fixed : int -> IntInf.int * bool * bool * bool
  val test_live_fence : unit -> bool
  val test_native_probe : (string -> unit) -> unit
  val test_native_stores : unit -> int * int
  val test_native_debits : unit -> IntInf.int list
  val test_native_text : int -> string -> unit
  val test_native_bound : IntInf.int -> string -> IntInf.int
  val test_goal_text : Abbrev.goal -> string
  val test_validate_goal : bool -> bool -> string -> unit
  val test_goal_snapshot : string -> string
  val test_legacy_validation : (unit -> 'a) -> 'a
val test_v2_encoder :
  ({compatibility:string,schema:string} -> string option) -> state ->
  {wire:string,exact:bool,atoms:int,types:int,terms:int,goals:int,
   bindings:int,documents:int,rows:int,
   descriptors:(string * string * string option) list,term_forms:int list,
   raw_features:int,numeric_features:int}
val test_encode_snapshot_v1 : hhAuthority.witness option -> state -> string
val test_encode_snapshot_v2 : hhAuthority.witness option -> state -> string
val test_encode_retained_v2 : stored -> string
val test_set_v2_probe : (string -> unit) -> unit
val test_v2_retained_rows : stored ->
  ((string * string list) * string list * string * int) list list
val test_v2_projection_rows : stored ->
  ((string * string list) * string list * string * int) list
val test_v2_stamps : stored ->
  (int * (string * string list) * string * int) list
val test_v2_size_parity :
  ({compatibility:string,schema:string} -> string option) -> state -> bool
end
SML
mv "$stage/scan.sig" "$stage/hhLearnDelta.sig"
sed '$d' "$stage/hhLearnDelta.sml" > "$stage/scan.sml"
cat >> "$stage/scan.sml" <<'SML'
fun test_legacy_validation action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !Codec.test_use_legacy_goal
      val _ = Codec.test_use_legacy_goal := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = Codec.test_use_legacy_goal := previous
    in Exn.release result end)
fun test_goal_snapshot text = let
  val c = "oracle-source" and schema = "oracle-schema"
  val origin = sequence "human" ["oracle"]
  val key = sequence "document" [c,schema,sequence "anonymous" [text],
    sequence "features" []]
  val strings = unique String.compare [c,schema,origin,key,"first"]
  fun refstr s = Codec.word (ordinal String.compare s strings)
  val descriptor = Codec.word 1 ^ refstr c ^ refstr schema ^
    Codec.word 1 ^ refstr "first"
  val row = refstr key ^ Codec.word 0 ^ Codec.word 0 ^ Codec.word 0 ^
    Codec.word 0 ^ Codec.word 1 ^ refstr origin ^ refstr origin ^
    Codec.word 8 ^ Codec.word 0
  val body = Codec.seq Codec.text strings ^ Codec.seq I [descriptor] ^
    Codec.seq I [row]
  fun envelope body = let val prefix = "HHDLTA01" ^ Codec.text body
    in prefix ^ Codec.checksum prefix end
  val inner = envelope body
in envelope (Codec.word 1 ^ Codec.seq Codec.text [inner] ^ Codec.word 0) end
fun test_goal_text goal = goal_text goal
fun test_validate_goal legacy active text = codec_guard 1000000 (fn () =>
  (if legacy then Codec.legacy_goal else Codec.goal)
    (ref (dempty codec_string_compare)) (Codec.new_work 1000000)
    ["oracle-source","oracle-target"] active text) ()
fun test_scan_limit bytes = !(#limit (Codec.new_scan bytes))
fun test_native_probe action = Codec.test_native_probe := action
fun test_native_stores () = (!Codec.test_type_stores,!Codec.test_const_stores)
fun test_native_debits () = rev (!Codec.test_type_debits)
fun reset_native_stats () =
  (Codec.test_type_builds := 0; Codec.test_const_builds := 0;
   Codec.test_type_hits := 0; Codec.test_const_hits := 0;
   Codec.test_type_stores := 0; Codec.test_const_stores := 0;
   Codec.test_type_debits := [])
val test_live_work_limits = ref (NONE : (IntInf.int * IntInf.int) option)
val test_live_ledger = ref ((0,0,0,0,0) :
  IntInf.int * IntInf.int * int * IntInf.int * int)
fun test_live_budget limit action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !Codec.test_live_limit
      val _ = Codec.test_live_limit := SOME limit
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = Codec.test_live_limit := previous
    in Exn.release result end)
fun test_live_limits limits action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_live_work_limits
      val _ = test_live_work_limits := SOME limits
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_live_work_limits := previous
    in Exn.release result end)
fun test_live_debits () = !test_live_ledger
fun test_live_step_probe action = Codec.test_live_step_probe := action
fun test_live_goals {enabled,entries,bytes,current} texts =
  codec_guard 1000000 (fn () => let
    val _ = reset_native_stats ()
    val fuel = case !test_live_work_limits of NONE => Codec.new_work 1000000
      | SOME (i,e) => Codec.Work {index=ref 0,expansion=ref 0,
          index_limit=i,expansion_limit=e}
    val cache = Codec.new_goal_cache
      (fn () => enabled andalso current ())
      (ref (dempty codec_string_compare)) fuel entries bytes
    val _ = app (#run cache "cache-target" true) texts
    val Codec.Work {index,expansion,...} = fuel
    val _ = test_live_ledger := (!index,!expansion,
      !(valOf (!Codec.byte_budget)),Codec.scan_used (),
      !(valOf (!Codec.comparison_budget)))
  in {types= !Codec.test_type_builds,constants= !Codec.test_const_builds,
      type_checks= !Codec.test_type_stores,
      constant_checks= !Codec.test_const_stores,
      debits=rev (!Codec.test_type_debits)} end) ()
(* Isolate the private-fuel boundary without allocating a large goal corpus.
   Public fuel is observed, never consumed by these bookkeeping probes. *)
fun test_live_past_fixed wire_bytes = codec_guard wire_bytes (fn () => let
  val fuel = Codec.new_work wire_bytes
  val _ = Codec.new_goal_cache (fn () => true)
    (ref (dempty codec_string_compare)) fuel 4096 33554432
  val memo = valOf (!Codec.test_live_instance)
  val key = Codec.LiveVar "budget"
  val native = Type.mk_vartype "budget"
  val _ = #remember_type memo key 134 native
  fun spend 0 _ = ()
    | spend n step = (step (); spend (n-1) step)
  val found = #type_entry memo 134 (fn step =>
    (spend 4194304 step; SOME key))
  val later = #type_entry memo 134 (fn step => (step (); SOME key))
  fun hit (SOME (_,SOME (_,value))) = PolyML.pointerEq (value,native)
    | hit _ = false
  val Codec.Work {index,expansion,...} = fuel
in (!Codec.test_live_selected,hit found,hit later,
    !index=0 andalso !expansion=0) end) ()
fun test_live_fence () = codec_guard 524289 (fn () => let
  val current = ref true
  val _ = Codec.new_goal_cache (fn () => !current)
    (ref (dempty codec_string_compare)) (Codec.new_work 524289)
    4096 33554432
  val memo = valOf (!Codec.test_live_instance)
  val key = Codec.LiveVar "budget"
  val _ = #remember_type memo key 134 (Type.mk_vartype "budget")
  fun lookup () = #type_entry memo 134 (fn step => (step (); SOME key))
  val _ = current := false
  val rejected = not (Option.isSome (lookup ()))
  val _ = current := true
in rejected andalso not (Option.isSome (lookup ())) end) ()
fun test_native_text bytes text = codec_guard bytes (fn () =>
  (reset_native_stats ();
   Codec.goal (ref (dempty codec_string_compare)) (Codec.new_work bytes)
     ["cache-source","cache-target"] true text)) ()
fun test_native_bound maximum text = codec_guard 1000000 (fn () => let
  val _ = reset_native_stats ()
  val used = ref (0 : IntInf.int)
  val fuel = Codec.Work {index=ref 0,expansion=used,
    index_limit=8000000,expansion_limit=maximum}
  val _ = Codec.goal (ref (dempty codec_string_compare)) fuel
    ["cache-source","cache-target"] true text
in !used end) ()
fun test_native_goal active goal = codec_guard 1000000 (fn () => let
  val _ = reset_native_stats ()
  val text = goal_text goal
  val nodes = case Codec.fields "goal-dag" text of [nodes,_,_] =>
      Codec.fields "nodes" nodes | _ => raise Fail "fixture goal"
  fun is_type wire = case Codec.frames wire of
      ["v",_] => true | "t"::_ => true | _ => false
  fun is_const wire = case Codec.frames wire of "C"::_ => true | _ => false
  val expected_types = length (List.filter is_type nodes)
  val expected_consts = length (List.filter is_const nodes)
  val _ = Codec.goal (ref (dempty codec_string_compare))
    (Codec.new_work 1000000) ["cache-source","cache-target"] active text
in (!Codec.test_type_builds,!Codec.test_const_builds,
    !Codec.test_type_hits,!Codec.test_const_hits,expected_types,expected_consts)
end) ()
fun test_scan_credit bytes counts = codec_guard bytes (fn () =>
  (app Codec.grant_incidence counts;
   case !(Codec.scan_budget) of SOME {limit,...} => !limit
     | NONE => raise Fail "missing scan budget")) ()
fun test_scan_guard bytes a b = codec_guard bytes
  (fn () => (Codec.spend_scan a; Codec.spend_scan b)) ()
fun test_scan_finish bytes charge = codec_guard bytes
  (fn () => (Codec.spend_scan charge; ignore (finish_wire ""))) ()
fun test_encode_general authority state =
  encode_snapshot_with false authority state
(* The public owner policy requires one descriptor. Exercise the private
   decoder's exact alias handling directly, and retain the unsupported outer
   envelope so the fixture can verify that the public boundary rejects it. *)
fun test_encode_mixed_owner authority state = let
  val {observations,payload_bytes,...} = usage state
  val bound = encoding_wire_bound payload_bytes observations 1
in codec_guard bound (fn () => let
    val inner = Codec.encode (authority_certificate authority) state
    val body = Codec.bounded_concat
      [Codec.word 1,Codec.seq Codec.text [inner],Codec.word 0]
    val prefix = Codec.bounded_concat ["HHDLTA01",Codec.text body]
  in (inner,finish_wire (Codec.envelope prefix (Codec.checksum prefix)))
  end) () end
fun test_decode_inner {context,authority} wire =
  codec_guard (size wire) (fn () => let
    fun certify descriptor = case authority of NONE => false
      | SOME token => hhAuthority.certify token descriptor
    val Codec.Loaded {projection,retained,inactive,...} =
      Codec.decode certify context wire
  in (projection,retained,inactive) end) ()
fun test_project_general (Stored {context,owners,stamps,...}) =
  stamp_projection owners (map #2 (dlist stamps))
    (project_general owners context)
fun test_set_active_probe action = test_active_probe := action
fun test_set_restore_limit n = Codec.restore_limit := n
fun test_goal_stats () = !Codec.goal_stats
fun test_without_premise_proofs action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_premise_proofs
      val _ = test_premise_proofs := false
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_premise_proofs := previous
    in Exn.release result end)
fun test_dual_arity_rejects bad_source =
  ((codec_guard 1000000 (fn () => let
      val source = "arity-source" and target = "arity-target"
      val bad = if bad_source then source else target
      val key = sequence "qualified-type" [bad,"min","bool"]
      val arities = ref (dadd key 1 (dempty codec_string_compare))
      val text = goal_text ([],boolSyntax.T)
    in Codec.goal arities (Codec.new_work 1000000)
         [source,target] true text end) (); false)
   handle CodecFailure (Malformed "foreign arity") => true)
fun test_goal_budget_rejects () =
  ((codec_guard 1000000 (fn () => Codec.goal
      (ref (dempty codec_string_compare)) (Codec.new_work 0)
      ["source","target"] true (goal_text ([],boolSyntax.T))) (); false)
   handle CodecFailure (Resource "index work") => true
        | CodecFailure (Resource "expansion work") => true)
fun test_set_combined_probe action = test_combined_probe := action
fun test_set_sequence_probe action = test_sequence_probe := action
fun test_active_goals () = !Codec.test_active_goals
fun test_reset_active_goals () = Codec.test_active_goals := 0
fun test_ordinary_restore action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_ordinary_classification
      val _ = test_ordinary_classification := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_ordinary_classification := previous
    in Exn.release result end)
fun test_set_classification_probe action = test_classification_probe := action
fun test_ordinary_counts_restore action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_ordinary_counts
      val _ = test_ordinary_counts := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_ordinary_counts := previous
    in Exn.release result end)
fun test_count_cache_stats () =
  (!test_count_cache_hits,!test_count_cache_misses)
fun test_set_observation_limit n = test_observation_limit := n
fun test_persistent_membership_restore action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_persistent_membership
      val _ = test_persistent_membership := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_persistent_membership := previous
    in Exn.release result end)
fun test_membership_limit maximum action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_active_payload_limit
      val saved = !test_payload_limit
      val _ = test_active_payload_limit := maximum
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_active_payload_limit := previous
      val _ = test_payload_limit := saved
    in Exn.release result end)
fun test_membership_ids (State {premise_ids,...}) = map #1 (dlist premise_ids)
fun test_membership_stats () = (!test_membership_visits,!test_membership_new)
fun test_set_membership_probe action = test_membership_probe := action
fun test_uncached_rebound action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_rebound_cache
      val _ = test_rebound_cache := false
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_rebound_cache := previous
    in Exn.release result end)
fun test_rebound_stats () =
  (!test_rebound_hits,!test_rebound_misses,!test_rebound_exact_calls)
fun test_set_rebound_limit n = test_rebound_limit := n
fun test_set_rebound_probe action = test_rebound_probe := action
fun test_persistent_df_restore action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_persistent_df
      val _ = test_persistent_df := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_persistent_df := previous
    in Exn.release result end)
fun test_trace_df_restore action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_df_trace
      val events = ref []
      val _ = test_df_trace := SOME events
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_df_trace := previous
    in (Exn.release result, rev (!events)) end)
fun test_set_df_probe action = test_df_probe := action
datatype row_result = RowValue of int | RowError of codec_error | RowInterrupt
fun test_row_scalar {legacy,number,wire,stop,initial} = let
  val position = ref initial
  val _ = test_row_known := false
  val u = (if legacy then Codec.oracle_row_word else Codec.row_word)
    wire stop position
  val parse = if number then
      (if legacy then Codec.oracle_row_number else Codec.row_number)
        wire stop position u
    else u
  val outcome = Exn.capture (fn () => codec_guard (size wire) parse ()) ()
  val result = case outcome of
      Exn.Res value => RowValue value
    | Exn.Exn (CodecFailure error) => RowError error
    | Exn.Exn Interrupt => RowInterrupt
    | Exn.Exn error => raise error
in (result,!position) end
fun test_legacy_rows_restore action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_legacy_rows
      val _ = test_legacy_rows := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_legacy_rows := previous
    in Exn.release result end)
fun test_set_row_probe action = test_row_probe := action
fun test_lookup_rejected reason action = ((action (); false)
  handle CodecFailure (Resource actual) => actual=reason)
fun test_atom_collisions () = codec_guard 1000000 (fn () => let
  val remaining = ref 100000
  fun charge () = if !remaining=0 then
      raise CodecFailure (Resource "index work")
    else remaining := !remaining-1
  val strings = List.tabulate (12,fn i => "common-prefix:" ^ Int.toString i)
  val expected = List.tabulate (12,fn i => i)
  val bytes = foldl (fn (s,n) => size s+n) 0 strings
  val (intern,stats) = Codec.new_atom_index charge (fn _ => 0w0) 12 100000
  val distinct = map intern strings=expected
  val promoted = stats ()=(12,bytes,1)
  val repeated = map intern (rev strings)=rev expected
  val count_limited = test_lookup_rejected "goal atoms"
    (fn () => ignore (intern "additional"))
  val _ = remaining := 2
  val work_limited = test_lookup_rejected "index work"
    (fn () => ignore (intern "more"))
  val _ = remaining := 100000
  val recovered = stats ()=(12,bytes,1) andalso map intern strings=expected
  val (byte_intern,byte_stats) = Codec.new_atom_index charge
    (fn _ => 0w0) 20 bytes
  val _ = app (ignore o byte_intern) strings
  val byte_limited = test_lookup_rejected "goal atoms"
    (fn () => ignore (byte_intern "x"))
in distinct andalso promoted andalso repeated andalso count_limited andalso
   work_limited andalso recovered andalso byte_limited andalso
   byte_stats ()=(12,bytes,1) andalso map byte_intern strings=expected end) ()
fun test_key_collisions () = codec_guard 1000000 (fn () => let
  val remaining = ref 100000
  fun charge () = if !remaining=0 then
      raise CodecFailure (Resource "index work")
    else remaining := !remaining-1
  val keys = List.tabulate (12,fn i => [1,2,i,4])
  val expected = List.tabulate (12,fn i => (i,true))
  val units = foldl (fn (k,n) => length k+n) 0 keys
  val made = ref 0
  fun make () = let val i = !made in made := i+1; i end
  val (intern,stats) = Codec.new_key_index charge (fn _ => 0w0) 12 100000
  fun add key = intern key make
  val distinct = map add keys=expected
  val promoted = stats ()=(12,units,1)
  val repeated = map add (rev keys)=
    rev (map (fn (i,_) => (i,false)) expected) andalso !made=12
  val count_limited = test_lookup_rejected "goal keys"
    (fn () => ignore (add [9]))
  val _ = remaining := 2
  val work_limited = test_lookup_rejected "index work"
    (fn () => ignore (add [0]))
  val _ = remaining := 100000
  val recovered = stats ()=(12,units,1) andalso !made=12 andalso
    map add keys=map (fn (i,_) => (i,false)) expected
  val (unit_intern,unit_stats) = Codec.new_key_index charge
    (fn _ => 0w0) 20 units
  val _ = made := 0
  val _ = app (fn k => ignore (unit_intern k make)) keys
  val unit_limited = test_lookup_rejected "goal keys"
    (fn () => ignore (unit_intern [9] make))
in distinct andalso promoted andalso repeated andalso count_limited andalso
   work_limited andalso recovered andalso unit_limited andalso !made=12 andalso
   unit_stats ()=(12,units,1) andalso
   map (fn k => unit_intern k make) keys=
     map (fn (i,_) => (i,false)) expected end) ()
fun test_hash_charges () = codec_guard 1000000 (fn () => let
  fun atom_reference text = let
    fun loop i h = if i=size text then h else loop (i+1)
      (Word64.* (Word64.xorb (h,
        Word64.fromInt (Char.ord (String.sub (text,i)))),0w16777619))
  in Word64.toInt (Word64.andb (loop 0 0w2166136261,0w255)) end
  fun atom text = let
    val used = valOf (!Codec.byte_budget)
    val start = !used
    val h = Codec.atom_hash text
  in !used-start=size text andalso Codec.slot h=atom_reference text end
  fun numeric key = let
    val charges = ref 0
    fun charge () = charges := !charges+1
    val h = Codec.numeric_key_hash charge key
    val old = foldl (fn (i,h) => Word64.*
      (Word64.xorb (h,Word64.fromInt i),0w16777619)) 0w2166136261 key
  in !charges=length key andalso Codec.slot h=
       Word64.toInt (Word64.andb (old,0w255)) end
  val strings = List.tabulate (5,fn i => String.implode
    (List.tabulate (List.nth ([0,1,4095,4096,4097],i),
       fn j => Char.chr (j mod 256))))
in List.all atom strings andalso
   List.all numeric [[],[0],[1,2,3],[200000000,0,19]] end) ()
(* Assert cleanup immediately after the production guard unwinds. The
   sentinel state differs from both guard defaults and fixture defaults. *)
fun test_compare_recovery interrupt pair =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val old_bytes = !codec_compare_bytes
      val old_steps = !codec_compare_steps
      val old_cache = !codec_compare_cache
      val sentinel_calls = ref 0
      fun sentinel_bytes _ = sentinel_calls := !sentinel_calls+1
      fun sentinel_steps () = sentinel_calls := !sentinel_calls+1
      val sentinel_rows = [("sentinel-a","sentinel-b",LESS)]
      val sentinel_cache = ref sentinel_rows
      val _ = codec_compare_bytes := sentinel_bytes
      val _ = codec_compare_steps := sentinel_steps
      val _ = codec_compare_cache := SOME sentinel_cache
      val outcome = Exn.capture (fn () => codec_guard 1000000 (fn () => let
          val _ = if interrupt then
              codec_compare_bytes := (fn _ => raise Interrupt)
            else case !(Codec.scan_budget) of
                SOME {limit,...} => limit := 0
              | NONE => raise Fail "missing scan budget"
        in ignore (codec_string_compare pair) end) ()) ()
      val restored =
        PolyML.pointerEq (!codec_compare_bytes,sentinel_bytes) andalso
        PolyML.pointerEq (!codec_compare_steps,sentinel_steps) andalso
        (case !codec_compare_cache of SOME current =>
           PolyML.pointerEq (current,sentinel_cache) andalso
           PolyML.pointerEq (!current,sentinel_rows) | NONE => false) andalso
        !sentinel_calls=0
      val expected = case outcome of
          Exn.Exn Interrupt => interrupt
        | Exn.Exn (CodecFailure (Resource "comparison scan")) => not interrupt
        | _ => false
      val _ = codec_compare_bytes := old_bytes
      val _ = codec_compare_steps := old_steps
      val _ = codec_compare_cache := old_cache
    in restored andalso expected end)
fun test_compare metered maximum interrupt_at pair =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val old_bytes = !codec_compare_bytes
      val old_steps = !codec_compare_steps
      val old_cache = !codec_compare_cache
      val charges = ref [] and total = ref 0 and calls = ref 0
      fun charge n = (calls := !calls+1;
        if !calls=interrupt_at then raise Interrupt else ();
        if n>maximum - !total then
          raise CodecFailure (Resource "comparison scan") else ();
        total := !total+n; charges := n :: !charges)
      val _ = codec_compare_bytes :=
        (if metered then charge else codec_compare_bytes_noop)
      val _ = codec_compare_steps := codec_compare_steps_noop
      val _ = codec_compare_cache := NONE
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ =>
          (codec_string_compare pair,rev (!charges)))) ()
      val _ = codec_compare_bytes := old_bytes
      val _ = codec_compare_steps := old_steps
      val _ = codec_compare_cache := old_cache
    in Exn.release result end)
fun test_neutral_arity_rejects () =
  ((codec_guard 1000000 (fn () => let
      val key = sequence "qualified-type" ["target","min","bool"]
      val arities = ref (dadd key 1 (dempty codec_string_compare))
    in Codec.goal arities (Codec.new_work 1000000)
         ["target"] false (goal_text ([],boolSyntax.T)) end) (); false)
   handle CodecFailure (Malformed "foreign arity") => true)
fun test_sequence initial tag fields = codec_guard 1000000 (fn () =>
  (Codec.byte_budget := SOME (ref initial);
   Codec.bounded_sequence tag fields)) ()
fun test_frames old initial s = codec_guard 1000000 (fn () =>
  (Codec.byte_budget := SOME (ref initial);
   (if old then Codec.oracle_frames else Codec.frames) s)) ()
fun test_span_frame_parity initial owner start len = let
  fun run old = let
    val used = ref initial
    val result = Exn.capture (codec_guard 1000000 (fn () =>
      (Codec.byte_budget := SOME used;
       if old then Codec.oracle_frames (String.substring(owner,start,len))
       else map Codec.span_text
         (Codec.span_frames {owner=owner,start=start,len=len})))) ()
  in (result,!used) end
  val (old,old_used) = run true
  val (current,current_used) = run false
in old_used=current_used andalso
  (case (old,current) of
       (Exn.Res a,Exn.Res b) => a=b
     | (Exn.Exn (CodecFailure a),Exn.Exn (CodecFailure b)) => a=b
     | (Exn.Exn Interrupt,_) => raise Interrupt
     | (_,Exn.Exn Interrupt) => raise Interrupt
     | _ => false)
end
type span_document_input =
  {key:string,compatibility:string,schema:string,subject:string option,
   features:int list}
datatype span_document_result = SpanDocumentValue of int
  | SpanDocumentError of codec_error | SpanDocumentInterrupt
fun test_span_document_with feature_hash old initial step_limit
    scan_limit interrupt_at
    ({key,compatibility,schema,subject,features}:span_document_input) = let
  val used = ref initial and steps = ref 0 and scan = ref 0
  val events = ref [] and goals = ref []
  fun goal context active text = goals := (context,active,text) :: !goals
  val result = Exn.capture (codec_guard 1000000 (fn () => let
    val _ = Codec.byte_budget := SOME used
    val _ = codec_compare_steps := (fn () =>
      (steps := !steps+1;
       if !steps>step_limit then
         raise CodecFailure (Resource "comparison work") else ()))
    val _ = codec_compare_bytes := (fn n =>
      (events := n :: !events;
       if length (!events)=interrupt_at then raise Interrupt else ();
       if n>scan_limit - !scan then
         raise CodecFailure (Resource "comparison scan") else ();
       scan := !scan+n))
  in (if old then Codec.oracle_document
      else Codec.document_with_hash feature_hash)
       goal true key compatibility schema subject features end)) ()
  val outcome = case result of Exn.Res n => SpanDocumentValue n
    | Exn.Exn (CodecFailure error) => SpanDocumentError error
    | Exn.Exn Interrupt => SpanDocumentInterrupt
    | Exn.Exn error => raise error
in (outcome,!used,!steps,rev (!events),rev (!goals)) end
fun test_span_document old initial steps scan interrupt input =
  test_span_document_with Codec.span_hash old initial steps scan interrupt
    input
fun test_feature_document old initial steps scan interrupt warm input = let
  val feature_hash = Codec.new_feature_hash 65536 16777216 64000000
  val _ = test_span_document_with feature_hash false 0 1000000
    2147483647 0 warm
in test_span_document_with feature_hash old initial steps scan interrupt
     input end
fun test_feature_hashes {entries,bytes,budget} spans = let
  val hash = Codec.new_feature_hash entries bytes budget
  val _ = test_feature_hash_calls := 0
  val results = map (fn (owner,start,len) => hash
    {owner=owner,start=start,len=len}) spans
in (results,!test_feature_hash_calls) end
fun test_feature_hash_interrupt () = let
  val hash = Codec.new_feature_hash 65536 16777216 1000000
  val span = {owner="prefixatom-suffix",start=6,len=4}
  val _ = test_feature_hash_calls := 0
  val _ = test_feature_hash_probe := (fn () => raise Interrupt)
  val stopped = (hash span; false) handle Interrupt => true
  val _ = test_feature_hash_probe := (fn () => ())
  val first = hash span
  val second = hash span
in stopped andalso first=hash_string "atom" andalso second=first andalso
   !test_feature_hash_calls=2 end
fun test_without_feature_hashes action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_plain_feature_hash
      val _ = test_plain_feature_hash := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_plain_feature_hash := previous
    in Exn.release result end)
fun test_reset_feature_hash_calls () = test_feature_hash_calls := 0
fun test_feature_hash_calls_count () = !test_feature_hash_calls
fun test_span_hash owner start len =
  Codec.span_hash {owner=owner,start=start,len=len}
fun test_span_bounds () = let
  fun rejects (owner,start,len) =
    ((codec_guard 1000000 (fn () =>
      Codec.span_frames {owner=owner,start=start,len=len}) (); false)
     handle CodecFailure (Malformed "frame bounds") => true)
in List.all rejects [("",~1,0),("",0,~1),("",1,0),("1:a",1,3),
     ("",valOf Int.maxInt,1),("1:a",2,valOf Int.maxInt)] end
fun test_nat old s = codec_guard 1000000
  (if old then Codec.oracle_nat else Codec.nat) s
fun test_decimal_slice finite s a b = codec_guard 1000000 (fn () =>
  Codec.canonical_decimal (if finite then Int.maxInt else NONE)
    (fn () => Codec.oracle_nat (String.substring (s,a,b-a))) s a b) ()
fun test_canonical_int old s = codec_guard 1000000 (fn () =>
  if old then case Int.fromString s of SOME n =>
      if Int.toString n=s then n else raise Fail "noncanonical integer"
    | NONE => raise Fail "integer"
  else Codec.canonical_int s) ()
(* Fixture-only exports: insert inside hhLearnDelta after structure Codec.
   Keep these out of the production signature. No HOL parsing or validation is
   bypassed by the encoder; this hook only inspects its symbolic output. *)
fun test_v2_encoder witness (state as State {observations,...}) = let
  val wire = Codec.encode_v2 witness state
  val meter = Codec.V2Syntax.new_meter ()
  val arena as {atoms,descriptors,types,terms,goals,bindings,documents,rows} =
    Codec.V2Syntax.parse meter {owner=wire,start=0,len=size wire}
  val _ = Codec.V2Syntax.check_layout meter arena
  val materialized = Codec.V2Syntax.materializer meter arena
  fun atom i = Vector.sub(atoms,i)
  fun list values = Vector.foldr op:: [] values
  val entries = Vector.fromList (map #2 (dlist observations))
  fun exact i = let
    val {document=d,premises,origins,representative,bytes,incidences} =
      Vector.sub(rows,i)
    val {descriptor,subject,features,...} = Vector.sub(documents,d)
    val {compatibility,schema,...} = Vector.sub(descriptors,descriptor)
    val e = Vector.sub(entries,i)
    val Observation {document=source,premises=ps,provenance,
                     bytes=bs,incidences=ns,...} = #observation e
    val subject = case subject of Codec.V2Syntax.Anonymous _ => NONE
      | Codec.V2Syntax.Saved b => SOME (#binding materialized b)
  in #document materialized d= #key source andalso
    atom compatibility= #compatibility source andalso
    atom schema= #schema source andalso subject= #subject_fact source andalso
    list features= #features source andalso
    map (#binding materialized) (list premises)=ps andalso
    map atom (list origins)=map #1 (dlist (#provenance e)) andalso
    atom representative=provenance andalso
    bytes+size (frame provenance)=bs andalso incidences=ns
  end
  fun every i = i=Vector.length rows orelse (exact i andalso every (i+1))
  fun descriptor {compatibility,schema,witness} =
    (atom compatibility,atom schema,Option.map atom witness)
  fun term_form (Codec.V2Syntax.Free _) = 0
    | term_form (Codec.V2Syntax.Bound _) = 1
    | term_form (Codec.V2Syntax.Const _) = 2
    | term_form (Codec.V2Syntax.Apply _) = 3
    | term_form (Codec.V2Syntax.Abs _) = 4
  val raw_features = Vector.foldl
    (fn ({raw,...}:Codec.V2Syntax.document,n) =>
      n+Codec.V2Syntax.refs_length raw)
    0 documents
  val numeric_features = Vector.foldl
    (fn ({features,...}:Codec.V2Syntax.document,n) => n+Vector.length features)
    0 documents
in {wire=wire,exact=Vector.length entries=Vector.length rows andalso every 0,
    atoms=Vector.length atoms,types=Vector.length types,
    terms=Codec.V2Syntax.table_length terms,goals=Vector.length goals,
    bindings=Vector.length bindings,documents=Vector.length documents,
    rows=Vector.length rows,descriptors=map descriptor (list descriptors),
    term_forms=unique Int.compare (map term_form
      (List.tabulate (Codec.V2Syntax.table_length terms,
        fn i => Codec.V2Syntax.table_sub(terms,i)))),
    raw_features=raw_features,numeric_features=numeric_features} end

(* Fixture-only readback. Insert inside hhLearnDelta after the stored type and
   helper definitions; no hook constructs a checked row or certificate. *)
fun test_v2_state_rows (State {observations,...}) =
  map (fn (key,e:entry) => let
    val Observation {provenance,incidences,...} = #observation e
  in (key,map #1 (dlist (#provenance e)),provenance,incidences) end)
    (dlist observations)
fun test_v2_retained_rows (Stored {owners,...}) =
  map (fn {part=Codec.Loaded {retained,...},...}:owner =>
    test_v2_state_rows retained) owners
fun test_v2_projection_rows stored =
  test_v2_state_rows (snapshot_projection stored)
fun test_v2_stamps (Stored {stamps,...}) =
  map (fn (_,{owner,source,origin,time}:stamp) =>
    (owner,source,origin,time)) (dlist stamps)
fun test_v2_size_parity witness state = codec_guard Codec.limit (fn () => let
  val wire=Codec.encode_v2 witness state
  val meter=Codec.V2Syntax.new_meter ()
  val arena=Codec.V2Syntax.parse meter {owner=wire,start=0,len=size wire}
  val _ = Codec.V2Syntax.check_layout meter arena
  val materialized=Codec.V2Syntax.materializer meter arena
  val logical=Codec.V2Syntax.logical_size meter arena materialized
in logical=size (Codec.encode witness state) end) ()

(* Layout readback validates its own inner tables, without the public
   single-descriptor-owner gate masking representative/duplicate failures. *)
fun test_v2_layout wire = codec_guard Codec.limit (fn () => let
  val meter = Codec.V2Syntax.new_meter ()
  val arena as {bindings,documents,...} = Codec.V2Syntax.parse meter
    {owner=wire,start=0,len=size wire}
  val _ = Codec.V2Syntax.check_layout meter arena
  val view = Codec.V2Syntax.materializer meter arena
in (Vector.foldri (fn (i,_,rest) => #binding view i::rest) [] bindings,
    Vector.foldri (fn (i,_,rest) => #document view i::rest) [] documents)
end) ()
(* Exercise shared owner counters at their actual existing boundaries.
   The rejecting call precedes the allocation marker, as prepare does. *)
fun test_v2_aggregate_limits source = let
  val parent = Codec.V2Syntax.new_meter ()
  val first = Codec.V2Syntax.owner_meter parent
  val second = Codec.V2Syntax.owner_meter parent
  val maximum = if source then Codec.limit else #payload_bytes limits
  fun charge meter n = if source then
      Codec.V2Syntax.claim_source meter (IntInf.fromInt n)
    else Codec.V2Syntax.claim_payload meter n
  val _ = charge first (maximum-1)
  val _ = charge second 1
  val allocated = ref false
  val failure = Exn.capture (fn () =>
    (charge (Codec.V2Syntax.owner_meter parent) 1; allocated := true)) ()
  val rejected = case failure of
      Exn.Exn (CodecFailure (Resource reason)) =>
        reason=(if source then "wire" else "semantic state")
    | _ => false
in rejected andalso not (!allocated) end
fun test_encode_snapshot_v1 authority state =
  encode_snapshot_with true authority state
fun test_encode_snapshot_v2 authority state =
  encode_snapshot_v2 authority state
fun test_encode_retained_v2 stored = encode_retained_v2 stored
fun test_set_v2_probe callback = test_v2_probe := callback
(* Fixture-only: insert inside hhLearnDelta work_before its final end. *)
structure ExactIndexFixture = struct
structure V = Codec.V2Syntax
fun scratch (V.Meter {scratch,...}) = !scratch
fun used_work (V.Meter {work,...}) =
  let val Codec.Work {index,...} = !work in !index end
fun resolves find values = Vector.foldli
  (fn (i,value,ok) => ok andalso find value=SOME i) true values
fun ints meter (values : int vector) = V.new_exact_index meter
  (fn _ => (V.step meter (); 0w0))
  (fn (a,b) => (V.step meter (); a=b))
  (fn i => (V.step meter (); Vector.sub(values,i)))
  (fn () => Vector.length values)
fun vector_hash meter values =
  (Vector.app (fn _ => V.step meter ()) values; 0w0)
fun vector_equal meter (left : int vector,right : int vector) = let
  fun loop i = i=Vector.length left orelse
    (V.step meter (); Vector.sub(left,i)=Vector.sub(right,i) andalso
     loop (i+1))
in Vector.length left=Vector.length right andalso loop 0 end
fun vectors meter equal (values : int vector vector) =
  V.new_exact_index meter (vector_hash meter) equal
    (fn i => (V.step meter (); Vector.sub(values,i)))
    (fn () => Vector.length values)

fun collision () = let
  val meter=V.new_meter ()
  val values=Vector.fromList [11,22,33]
  val index=ints meter values
  val _ = List.app (#remember index) [0,1,2]
  val work_before=used_work meter
  val ok= #indexed index ()=3 andalso resolves (#find index) values andalso
    #find index 44=NONE andalso used_work meter>work_before
  val _ = #close index ()
  val after=scratch meter
  val _ = #close index ()
in ok andalso after=96 andalso scratch meter=after andalso
  #indexed index ()=0 end

fun zero () = let
  fun check room = let
    val meter=V.new_meter ()
    val reserved=V.scratch_limit-room
    val _ = V.reserve meter reserved
    val values=Vector.fromList [4,8,12]
    val index=ints meter values
    val _ = List.app (#remember index) [0,1,2]
    val work_before=used_work meter
    val ok= #indexed index ()=0 andalso resolves (#find index) values andalso
      #find index 99=NONE andalso used_work meter>work_before
    val _ = #close index ()
  in ok andalso scratch meter=reserved end
in check 0 andalso check 2080 end

fun suffix () = let
  val meter=V.new_meter ()
  val reserved=V.scratch_limit-2224
  val _ = V.reserve meter reserved
  val values=Vector.fromList (map Vector.fromList
    [[1,2],[3,4],[3,4],[5,6]])
  val index=vectors meter (vector_equal meter) values
  val _ = List.app (#remember index) [0,1,2,3]
  val work_before=used_work meter
  val ok= #indexed index ()=1 andalso scratch meter=V.scratch_limit andalso
    #find index (Vector.fromList [1,2])=SOME 0 andalso
    #find index (Vector.fromList [3,4])=SOME 1 andalso
    #find index (Vector.fromList [5,6])=SOME 3 andalso
    #find index (Vector.fromList [3,5])=NONE andalso
    used_work meter>work_before
  val _ = #close index ()
in ok andalso scratch meter=reserved+96 end

fun eviction () = let
  val meter=V.new_meter ()
  val values=Vector.fromList [10,20,30,40]
  val index=ints meter values
  val _ = List.app (#remember index) [0,1,2,3]
  val indexed= #indexed index ()=4
  val _ = V.reserve meter (V.scratch_limit-96)
  val work_before=used_work meter
  val ok=indexed andalso #indexed index ()=0 andalso
    scratch meter=V.scratch_limit andalso resolves (#find index) values andalso
    #find index 50=NONE andalso used_work meter>work_before
  val rejected=((V.reserve meter 1; false)
    handle CodecFailure (Resource "v2 scratch") => true)
  val _ = #close index ()
in ok andalso rejected andalso scratch meter=V.scratch_limit end

fun interrupt () = let
  fun check limited = let
    val meter=V.new_meter ()
    val _ = if limited then V.reserve meter (V.scratch_limit-2224) else ()
    val values=Vector.fromList (map Vector.fromList [[1,1],[2,2],[3,3]])
    val remaining=ref 0
    fun equal pair =
      (if !remaining=1 then (remaining := 0; raise Interrupt)
       else if !remaining>1 then remaining := !remaining-1 else ();
       vector_equal meter pair)
    val index=vectors meter equal values
    val _ = List.app (#remember index) [0,1,2]
    val prefix= #indexed index ()
    val charged=scratch meter
    val work_before=used_work meter
    val _ = remaining := 2
    val interrupted=((#find index (Vector.fromList [2,2]); false)
      handle Interrupt => true)
    val stable= #indexed index ()=prefix andalso scratch meter=charged
    val charged_work=used_work meter>work_before
    val recovered=resolves (#find index) values andalso
      #find index (Vector.fromList [4,4])=NONE
    val _ = #close index ()
  in interrupted andalso stable andalso charged_work andalso recovered end
in check false andalso check true end
end
fun test_exact_index_collision () = ExactIndexFixture.collision ()
fun test_exact_index_zero () = ExactIndexFixture.zero ()
fun test_exact_index_suffix () = ExactIndexFixture.suffix ()
fun test_exact_index_eviction () = ExactIndexFixture.eviction ()
fun test_exact_index_interrupt () = ExactIndexFixture.interrupt ()

(* Fixture-only numeric spelling/remap oracle; syntax parsing, not trust. *)
structure SerializerNumericFixture = struct
structure V = Codec.V2Syntax
fun table values =
  {length=Vector.length values,sub=fn i => Vector.sub(values,i)}
fun empty () = {length=0,sub=fn _ => raise Fail "empty fixture table"}
fun run () = codec_guard 1000000 (fn () => let
  val low=case Int.minInt of NONE => [] | SOME n => [n]
  val high=case Int.maxInt of NONE => [] | SOME n => [n]
  val features=Vector.fromList (low @
    [~1000,~999,~100,~99,~10,~9,~1,0,1,9,10,99,100,999,1000] @ high)
  val bytes=Vector.foldl (fn (n,total) =>
    total+4+size(Int.toString n)) 127 features
  val closed=ref 0
  val encoding=Codec.V2Encoding
    {atoms=table (Vector.fromList
       [{text="c",original=2},{text="s",original=0},{text="x",original=1}]),
     descriptors=table (Vector.fromList
       [{compatibility=2,schema=0,witness=NONE}]),
     types=table (Vector.fromList [V.Var 1]),
     terms=table (Vector.fromList [V.Free(1,0)]),
     goals=table (Vector.fromList
       [{hypotheses=Vector.fromList [],conclusion=0}]),
     bindings=empty (),
     documents=table (Vector.fromList [{descriptor=0,subject=V.Anonymous 0,
       raw=V.OwnedRefs(Vector.fromList []),features=features}]),
     rows=empty (),atom_id=fn old => case old of 0 => 1 | 1 => 2 | 2 => 0
       | _ => raise Fail "fixture atom ID",
     bytes=bytes,meter=V.new_meter (),close=fn () => closed := !closed+1}
  val wire=Codec.serialize_v2 encoding
  val arena=V.parse (V.new_meter ()) {owner=wire,start=0,len=size wire}
  (* Header/tables before the first numeric feature payload in this fixture:
     12+19 atoms+16 descriptors+12 types+16 terms+12 goals+4 bindings+
     24 document/count fields. Compare the actual bytes to the Basis oracle. *)
  val position=ref (12+19+16+12+16+12+4+24)
  val word=Codec.row_word wire (size wire-8) position
  fun exact (number,ok) = let
    val count=word ()
    val expected=Int.toString number
    val same=count=size expected andalso
      String.substring(wire,!position,count)=expected
    val _ = position := !position+count
  in ok andalso same end
  val exact_fields=Vector.foldl exact true features andalso
    !position=size wire-12
  val {features=parsed,...}=Vector.sub(#documents arena,0)
  val descriptor=Vector.sub(#descriptors arena,0)
  val remapped=(case (Vector.sub(#types arena,0),
                     V.table_sub(#terms arena,0)) of
      (V.Var 2,V.Free(2,0)) => true | _ => false)
in !closed=1 andalso size wire=bytes andalso exact_fields andalso
  V.vector_list parsed=V.vector_list features andalso
  #compatibility descriptor=0 andalso #schema descriptor=1 andalso remapped
end) ()
end
fun test_serialize_v2_numbers () = SerializerNumericFixture.run ()

(* Fixture-only: the actual shared-meter helper supplies all index behavior. *)
structure ExactIndexScalingFixture = struct
structure V = Codec.V2Syntax
fun scratch (V.Meter {scratch,...}) = !scratch
fun used_work (V.Meter {work,...}) =
  let val Codec.Work {index,...} = !work in !index end
fun hints () = let
  fun check forced = let
    val meter=V.new_meter ()
    val values=Vector.fromList [0,256,512,768]
    val comparisons=ref 0
    fun hash value =
      (V.step meter (); if forced then 0w0 else Word.fromInt value)
    fun equal (a:int,b:int) =
      (V.step meter (); comparisons := !comparisons+1; a=b)
    val index=V.new_exact_index meter hash equal
      (fn i => (V.step meter (); Vector.sub(values,i)))
      (fn () => Vector.length values)
    val _ = List.app (#remember index) [0,1,2,3]
    val work_before=used_work meter
    val miss= #find index 1024=NONE
    val miss_compares= !comparisons
    val _ = comparisons := 0
    val hit= #find index 256=SOME 1
    val hit_compares= !comparisons
    val covered= #indexed index ()=4
    val _ = #close index ()
  in covered andalso miss andalso hit andalso
    used_work meter>work_before andalso
    (if forced then miss_compares=4 andalso hit_compares>0
     else miss_compares=0 andalso hit_compares=1) end
in check false andalso check true end
fun growth () = let
  val count=1025
  val values=Vector.tabulate(count+2,
    fn i => if i=count then 17 else if i=count+1 then 4096 else i)
  fun make meter = V.new_exact_index meter
    (fn value => (V.step meter (); Word.fromInt value))
    (fn (a:int,b:int) => (V.step meter (); a=b))
    (fn i => (V.step meter (); Vector.sub(values,i)))
    (fn () => Vector.length values)
  fun remember add stop = List.app add
    (List.tabulate(stop,fn i => i))
  fun prefix_resolves find stop = let
    fun loop i = i=stop orelse (find i=SOME i andalso loop (i+1))
  in loop 0 end
  fun grown () = let
    val meter=V.new_meter ()
    val index=make meter
    val _ = remember (#remember index) 512
    val initial= #capacity index ()=256 andalso #indexed index ()=512
    val _ = #remember index 512
    val once= #capacity index ()=512 andalso #indexed index ()=513
    val _ = List.app (#remember index) (List.tabulate(512,fn i => i+513))
    val twice= #capacity index ()=1024 andalso #indexed index ()=count
    val ok=initial andalso once andalso twice andalso
      prefix_resolves (#find index) count andalso
      #find index 17=SOME 17 andalso
      #find index 4096=SOME (count+1) andalso #find index 5000=NONE
    val _ = #close index ()
  in ok andalso scratch meter=96 end
  fun bounded () = let
    val meter=V.new_meter ()
    val index=make meter
    val _ = remember (#remember index) 512
    val reserved=V.scratch_limit-scratch meter-48
    val _ = V.reserve meter reserved
    val _ = #remember index 512
    val ok= #capacity index ()=256 andalso #indexed index ()=513 andalso
      scratch meter=V.scratch_limit andalso
      prefix_resolves (#find index) 513 andalso
      #find index 17=SOME 17 andalso #find index 4096=SOME (count+1)
    val _ = #close index ()
  in ok andalso scratch meter=reserved+96 end
  fun interrupted () = let
    val meter=V.new_meter ()
    val index=make meter
    val _ = remember (#remember index) 512
    val charged=scratch meter
    val work_before=used_work meter
    val V.Meter {peak,...}=meter
    val peak_before= !peak
    val _ = V.test_exact_index_step_remaining := 10
    val raised=((#remember index 512; false) handle Interrupt => true)
    val stable= #capacity index ()=256 andalso #indexed index ()=512 andalso
      scratch meter=charged andalso used_work meter>work_before andalso
      !peak>peak_before andalso !V.test_exact_index_step_remaining=0
    val _ = V.test_exact_index_step_remaining := 0
    val _ = #remember index 512
    val recovered= #capacity index ()=512 andalso #indexed index ()=513 andalso
      prefix_resolves (#find index) 513 andalso #find index 17=SOME 17
    val _ = #close index ()
  in raised andalso stable andalso recovered andalso scratch meter=96 end
in grown () andalso bounded () andalso interrupted () end
end
fun test_exact_index_hints () = ExactIndexScalingFixture.hints ()
fun test_exact_index_growth () = ExactIndexScalingFixture.growth ()


local
structure V = Codec.V2Syntax
in
fun test_compact_terms wire malformed = let
  val meter as V.Meter {scratch,work,...} = V.new_meter ()
  val {terms,...} = V.parse meter {owner=wire,start=0,len=size wire}
  val count = V.table_length terms
  val charged = !scratch
  val Codec.Work {index,...} = !work
  val work_before = !index
  val values = Vector.tabulate(count,fn i => V.table_sub(terms,i))
  val same = Vector.foldli (fn (i,value,ok) =>
    ok andalso V.table_sub(terms,i)=value) true values
  fun invalid i = case Exn.capture (fn () => V.table_sub(terms,i)) () of
      Exn.Exn (Fail "v2 reference") => true
    | Exn.Exn Interrupt => raise Interrupt | _ => false
  val eager = case Exn.capture (fn () => V.parse (V.new_meter ())
      {owner=malformed,start=0,len=size malformed}) () of
      Exn.Exn (Fail "v2 reference") => true
    | Exn.Exn Interrupt => raise Interrupt | _ => false
in same andalso count>0 andalso !scratch=charged andalso !index>work_before
  andalso invalid (~1) andalso invalid count andalso eager end
fun test_compact_materializer wire = let
  val meter = V.new_meter ()
  val arena as {goals,...} = V.parse meter
    {owner=wire,start=0,len=size wire}
  val view = V.materializer meter arena
  fun check i = let
    val expected = #goal_size view i
    val nodes = #nodes view i
    val _ = #release_nodes view nodes
    val text = #goal view i
    val nodes = #nodes view i
    val _ = #release_nodes view nodes
  in size text>0 andalso expected=size text andalso #goal view i=text
    andalso #goal_size view i=expected end
  val normal = Vector.foldri (fn (i,_,ok) => check i andalso ok) true goals
  val fresh_view = V.materializer meter arena
  val _ = V.test_exact_index_step_remaining := 1
  val failure = Exn.capture (#goal_size fresh_view) 0
  val _ = V.test_exact_index_step_remaining := 0
  val interrupted = case failure of Exn.Exn Interrupt => true | _ => false
in normal andalso Vector.length goals>0 andalso interrupted andalso
  #goal_size fresh_view 0=size (#goal fresh_view 0) end
fun test_compact_symbol_eviction action = let
  val prior = !test_v2_evict_symbols
  val _ = test_v2_evictions := 0
  val _ = test_v2_evict_symbols := true
  val outcome = Exn.capture action ()
  val evictions = if not (!test_v2_evict_symbols) then
    !test_v2_evictions else 0
  val _ = test_v2_evict_symbols := prior
in (Exn.release outcome,evictions) end

end

(* Private fixture: exercise the real checked parser and raw-reference view. *)
structure RawRefsFixture = struct
structure V = Codec.V2Syntax
fun parse wire = V.parse (V.new_meter ())
  {owner=wire,start=0,len=size wire}
fun first ({documents,...}:V.arena) = Vector.sub(documents,0)
fun owned ({descriptor,subject,raw,features}:V.document) : V.document =
  {descriptor=descriptor,subject=subject,features=features,
   raw=V.OwnedRefs(Vector.fromList(V.refs_list (V.new_meter ()) raw))}
fun arena_docs
    ({atoms,descriptors,types,terms,goals,bindings,rows,...}:V.arena)
    documents : V.arena =
  {atoms=atoms,descriptors=descriptors,types=types,terms=terms,goals=goals,
   bindings=bindings,documents=documents,rows=rows}
fun table vector =
  {length=Vector.length vector,sub=fn i => Vector.sub(vector,i)}
fun serialize bytes
    ({atoms,descriptors,types,terms,goals,bindings,documents,rows}:V.arena) =
  Codec.serialize_v2 (Codec.V2Encoding
    {atoms=table(Vector.mapi (fn (i,text) => {text=text,original=i}) atoms),
     descriptors=table descriptors,types=table types,terms=terms,
     goals=table goals,bindings=table bindings,documents=table documents,
     rows=table rows,atom_id=fn i => i,bytes=bytes,meter=V.new_meter (),
     close=fn () => ()})
fun equivalence wire = codec_guard 10000000 (fn () => let
  val owner="prefix" ^ wire ^ "suffix"
  val arena=V.parse (V.new_meter ())
    {owner=owner,start=6,len=size wire}
  val document=first arena
  val copied=owned document
  val raw= #raw document and copy= #raw copied
  val meter=V.new_meter ()
  val lists=V.refs_list meter raw=V.refs_list meter copy
  val sums=V.refs_foldl meter (op +) 0 raw=V.refs_foldl meter (op +) 0 copy
  val keys=V.arena_keys meter (fn i => Vector.sub(#descriptors arena,i))
  val (hash,equal)= #documents keys
  val exact=hash document=hash copied andalso equal(document,copied) andalso
    equal(copied,document)
  val copied_arena=arena_docs arena (Vector.fromList [copied])
  val materialized=V.materializer (V.new_meter ()) arena
  val copied_materialized=V.materializer (V.new_meter ()) copied_arena
  val canonical= #document materialized 0= #document copied_materialized 0
    andalso #document_size materialized 0=
      #document_size copied_materialized 0
  val preserved=(case raw of V.WireRefs {owner=original,...} =>
    PolyML.pointerEq(owner,original) | _ => false)
in lists andalso sums andalso exact andalso canonical andalso preserved
  andalso serialize (size wire) arena=wire
  andalso serialize (size wire) copied_arena=wire
end) ()
fun bounds wire = codec_guard 10000000 (fn () => let
  val document=first(parse wire)
  val raw= #raw document and copy= #raw(owned document)
  val count=V.refs_length raw
  val meter=V.new_meter ()
  fun rejected view i =
    ((V.refs_sub meter view i; false) handle Subscript => true)
  val valid=count>0 andalso V.refs_sub meter raw 0=V.refs_sub meter copy 0
    andalso V.refs_sub meter raw (count-1)=V.refs_sub meter copy (count-1)
in valid andalso rejected raw ~1 andalso rejected raw count andalso
  rejected copy ~1 andalso rejected copy count andalso
  V.refs_length raw=V.refs_length copy
end) ()
fun failure wire = (parse wire; "accepted")
  handle Fail reason => reason
    | CodecFailure (Resource reason) => "resource:" ^ reason
    | Interrupt => raise Interrupt
fun prevalidation wire = codec_guard 10000000 (fn () => let
  val arena=parse wire
  val {raw,...}=first arena
  val (start,count)=case raw of V.WireRefs {start,count,...} => (start,count)
    | _ => raise Fail "expected wire references"
  val _ = if count>=2 then () else raise Fail "expected two raw references"
  val first=V.refs_sub (V.new_meter ()) raw 0
  fun replace text position value = String.substring(text,0,position) ^
    value ^ String.extract(text,position+size value,NONE)
  fun seal text = let val prefix=String.substring(text,0,size text-8)
    in prefix ^ Codec.checksum prefix end
  fun change position value = seal(replace wire position value)
  val duplicate=change (start+4) (Codec.word first)
  val out_of_range=change start (Codec.word(Vector.length(#atoms arena)))
  val truncated=change (start-4) (Codec.word((size wire-8-start) div 4+1))
  val numeric_start=start+4*count+8
  val bad_numeric=change numeric_start "x"
  val both_order_and_numeric=seal(replace duplicate numeric_start "x")
  val both_ref_and_numeric=seal(replace out_of_range numeric_start "x")
in failure duplicate="v2 features" andalso
  failure out_of_range="v2 reference" andalso
  failure truncated="resource:v2 count" andalso
  failure bad_numeric="integer" andalso
  failure both_order_and_numeric="integer" andalso
  failure both_ref_and_numeric="v2 reference"
end) ()
end
fun test_raw_refs_equivalence wire = RawRefsFixture.equivalence wire
fun test_raw_refs_bounds wire = RawRefsFixture.bounds wire
fun test_raw_refs_prevalidation wire = RawRefsFixture.prevalidation wire

end
SML
mv "$stage/scan.sml" "$stage/hhLearnDelta.sml"
cat > "$stage/Holmakefile" <<MAKE
INCLUDES = $HOLDIR/src/holyhammer $HOLDIR/src/AI/machine_learning/reference
hhLearnDelta.uo: hhAuthority.uo
selftest.uo: hhLearnDelta.uo hhAuthority.uo
MAKE
cd "$stage"
"$HOLDIR/bin/Holmake" selftest.uo
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run selftest
