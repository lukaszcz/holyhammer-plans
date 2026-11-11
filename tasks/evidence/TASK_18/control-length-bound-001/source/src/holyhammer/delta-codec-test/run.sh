#!/bin/sh
# The fixture authority is confined to an isolated build directory.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
source_dir=$(CDPATH= cd -- "$here/.." && pwd)
: "${HOLDIR:?set HOLDIR to a configured HOL installation}"
stage=$(mktemp -d "${TMPDIR:-/tmp}/hh-delta-codec-test.XXXXXXXX")
# A signal may leave a foreground child running; preserve its inputs.
on_signal () {
  trap - 0 HUP INT TERM
  printf 'Interrupted; retained test stage: %s\n' "$stage" >&2
  exit "$1"
}
trap 'rm -rf "$stage"' 0
trap 'on_signal 129' HUP
trap 'on_signal 130' INT
trap 'on_signal 143' TERM
cp "$source_dir/hhLearnDelta.sig" "$source_dir/hhLearnDelta.sml" "$stage/"
# Public numeric attachment uses the declared fixed HOLDIR implementation.
cp "$HOLDIR/src/holyhammer/hhNB.sig" "$HOLDIR/src/holyhammer/hhNB.sml" \
  "$HOLDIR/src/holyhammer/hhNBData.sig" \
  "$HOLDIR/src/holyhammer/hhNBData.sml" "$stage/"
cp "$here/hhAuthority.sig" "$here/hhAuthority.sml" \
  "$here/selftest.sml" "$here/legacy-goal.sml" "$stage/"
# Inject a fixture-only callback precisely before an active count-cell charge.
cp "$here/crc-save-selftest.sml" "$stage/crc-save-selftest.sml"
cp "$here/crc-restart-selftest.sml" "$stage/crc-restart-selftest.sml"
python3 - "$stage/hhLearnDelta.sml" \
  "$here/reference/original-captured-writer.sml" \
  "$here/checked-identity-inject.py" <<'PYCODE'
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
  'val test_symbol_probe = ref (fn (_ : string) => ())\n' +
  'val test_symbol_no_fill = ref false\n' +
  'val test_neutral_disabled = ref false\n' +
  'val test_neutral_force_deny = ref false\n' +
  'val test_neutral_hits = ref 0\n' +
  'val test_neutral_misses = ref 0\n' +
  'val test_neutral_probe = ref (fn (_ : string) => ())\n' +
  'val test_symbol_activations = ref 0\n' +
  'val test_disable_atom_hash = ref false\n' +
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
  '                  val _ = if not(Option.isSome(#1 original)) andalso\n'
  '                    list_compare identity_compare (#2 original,ps)=EQUAL\n'
  '                    then ()\n'
  '                    else raise Fail "prepared classification differs"\n'
  '                  val _ = (!test_classification_probe) ()\n'
  '                in if !test_ordinary_classification then original\n'
  '                   else (NONE,ps) end')
anchor = 'fun bf s = let val prefix = decimal_text (size s) ^ ":"'
assert s.count(anchor) == 1
s = s.replace(anchor, anchor + '\n      val _ = (!test_sequence_probe) ()')
anchor = ('fun feature f = let\n'
          '      val _ = (!codec_restore_step) 50')
assert s.count(anchor) == 1
s = s.replace(anchor, 'fun feature f = let\n'
  '      val _ = (!test_active_probe) ()\n'
  '      val _ = (!codec_restore_step) 50')
anchor = 'List.app (fn _ => (!codec_restore_step) 50) fs'
assert s.count(anchor) == 1
s = s.replace(anchor,
  'List.app (fn _ => ((!test_active_probe) (); '
  '(!codec_restore_step) 50)) fs')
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
replace_once('fun update_document_with_old update_df',
  'val test_lookup_plain = ref false\n'
  'val test_lookup_reads = ref 0\n'
  'val test_lookup_probe = ref (fn () => ())\n'
  'val test_document_limit = ref (#documents limits)\n'
  'fun test_lookup_read action =\n'
  '  (test_lookup_reads := !test_lookup_reads+1;\n'
  '   (!test_lookup_probe) (); action ())\n'
  'fun update_document_with_old update_df')
replace_once('(Redblackmap.peek (documents, #key doc)) amount doc state',
  '(test_lookup_read (fn () =>\n'
  '      Redblackmap.peek (documents, #key doc))) amount doc state')
replace_once('{member = fn () => dmem key documents,\n'
  '   entry = fn () => Redblackmap.peek (documents, key)}',
  '{member = fn () => test_lookup_read (fn () => dmem key documents),\n'
  '   entry = fn () => test_lookup_read\n'
  '     (fn () => Redblackmap.peek (documents, key))}')
replace_once('val result = Redblackmap.peek (documents, key)',
  'val result = test_lookup_read\n'
  '      (fn () => Redblackmap.peek (documents, key))')
replace_once('add_with_document_lookup cached_document_lookup\n',
  'add_with_document_lookup\n'
  '                (if !test_lookup_plain then document_lookup\n'
  '                 else cached_document_lookup)\n')
replace_once('document_count () < #documents limits',
  'document_count () < !test_document_limit')
replace_once('type admission_view =',
  'val test_observation_limit = ref (#observations limits)\n'
  'val test_payload_limit = ref (#payload_bytes limits)\n'
  'val test_incidence_limit = ref (#total_incidences limits)\n'
  'type admission_view =')
replace_once('bound (observation_count () < #observations limits)',
  'bound (observation_count () < !test_observation_limit)')
replace_once('bound (incidences + obsinc <= #total_incidences limits)',
  'bound (incidences + obsinc <= !test_incidence_limit)')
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
replace_once('(batch_premises all_ps premises)\n'
  '                (batch_counts NONE false indexed_ps ps)',
  '(if !test_persistent_membership then register_premises\n'
  '                 else batch_premises all_ps premises)\n'
  '                (if !test_ordinary_counts then update_counts\n'
  '                 else batch_counts NONE false indexed_ps ps)')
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
replace_once('(Array.update (seen_premises,i,true);\n'
  '                   bytes + identity_framed_length p)',
  '(test_membership_new := !test_membership_new+1;\n'
  '                   Array.update (seen_premises,i,true);\n'
  '                   bytes + identity_framed_length p) end')
replace_once('| _ => generic_active ()\n',
  '| _ => generic_active ()\n'
  '            val _ = test_payload_limit := #payload_bytes limits\n')
replace_once('val premise_ids = Redblackmap.fromOrderedList',
  'val premise_ids = if !test_persistent_membership then premise_ids else\n'
  '              Redblackmap.fromOrderedList')
replace_once('(fn old => update_document_with_old (batch_df NONE) (old ()))\n'
  '                classified',
  '(if !test_persistent_df then (fn _ => test_original_update_document)\n'
  '                 else fn old =>\n'
  '                   update_document_with_old (batch_df NONE) (old ()))\n'
  '                classified')
replace_once('premise_ids,ndocs,active,bytes,incidences,...} =\n'
  '              provisional',
  'premise_ids,counts=ordinary_counts,df=ordinary_df,\n'
  '                       ndocs,active,bytes,incidences,...} =\n'
  '              provisional')
replace_once('val counts = Redblackmap.fromOrderedList identity_compare\n'
  '              (map freeze (dlist (!staged_counts)))',
  'val counts = if !test_ordinary_counts then ordinary_counts else\n'
  '              Redblackmap.fromOrderedList identity_compare\n'
  '                (map freeze (dlist (!staged_counts)))')
replace_once('val df = Redblackmap.fromOrderedList Int.compare\n'
  '              (ordered staged_df)',
  'val df = if !test_persistent_df then ordinary_df else\n'
  '              Redblackmap.fromOrderedList Int.compare\n'
  '                (ordered staged_df)')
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
  '    fun insert_with register (o1,s)',
  'else raise CodecFailure (Resource "restore work") end\n'
  '    fun insert_with register (o1,s)')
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
replace_once('      in proof end\n      fun live proof',
  '        val _ = (!test_v2_probe) "neutral-after"\n'
  '        val _ = check_current ()\n'
  '      in proof end\n      fun live proof')
replace_once('if count>(V2Syntax.scratch_limit-96) div 64 orelse',
  'if !test_neutral_disabled orelse\n'
  '                 count>(V2Syntax.scratch_limit-96) div 64 orelse')
replace_once('not(V2Syntax.optional_cells meter (count+1) 64)',
  'not(let val V2Syntax.Meter {scratch,...}=meter\n'
  '                   val held=if !test_neutral_force_deny then\n'
  '                     V2Syntax.scratch_limit- !scratch else 0\n'
  '                   val _=V2Syntax.reserve meter held\n'
  '                   val answer=V2Syntax.optional_cells meter (count+1) 64\n'
  '                   val _=V2Syntax.release meter held\n'
  '                 in answer end)')
replace_once('val outcome = Exn.capture (fn () => Array.array(count,NONE :',
  'val outcome = Exn.capture (fn () =>\n'
  '                  ((!test_neutral_probe) "admit"; Array.array(count,NONE :')
replace_once('(string * v2_goal_certificate) option)) ()',
  '(string * v2_goal_certificate) option))) ()')
replace_once('val proof = case cached of SOME proof => let',
  'val proof = case cached of SOME proof => let\n'
  '            val _ = test_neutral_hits := !test_neutral_hits+1')
replace_once('          | NONE => let\n'
  '            val ids = V2Syntax.materialized_nodes view false goal',
  '          | NONE => let\n'
  '            val _ = test_neutral_misses := !test_neutral_misses+1\n'
  '            val _ = (!test_neutral_probe) "miss"\n'
  '            val ids = V2Syntax.materialized_nodes view false goal')
replace_once('fun live proof = let\n'
  '        val (goal,_) = inspect proof',
  'fun live proof = let\n'
  '        val (goal,_) = inspect proof\n'
  '        val _ = (!test_v2_probe) "live-before"\n'
  '        val _ = check_current ()')
replace_once('in V2Syntax.release_nodes meter ids end\n'
  '        val _ = check_current ()',
  'in V2Syntax.release_nodes meter ids end\n'
  '        val _ = (!test_v2_probe) "live-after"\n'
  '        val _ = check_current ()')
replace_once('PolyML.pointerEq(saved,scope) andalso i=expected then\n'
  '          check_current ()',
  'PolyML.pointerEq(saved,scope) andalso i=expected then\n'
  '          ((!test_v2_probe) "certificate-hit"; check_current ())')
# Byte marks prove the same hit without constructing a certificate object.
# Observe it immediately before the same current fence, as on the old path.
replace_once('if cached_byte i then check_current() else case cached_symbol i of',
  'if cached_byte i then\n'
  '          ((!test_v2_probe) "certificate-hit"; check_current())\n'
  '        else case cached_symbol i of')
restore_call = ('val loaded = restore_checked_with\n'
  '        (SOME {binding_count=nb,rows=rows})\n'
  '        (SOME meter) (#current proofs) ctx table')
replace_once(restore_call,
  'val _ = (!test_v2_probe) "admission-before"\n'
  '      ' + restore_call + '\n'
  '      val _ = (!test_v2_probe) "admission-after"')
replace_once('(* Boundary before any private validation certificate exists. *)'
  '\n    val _ = current ()',
  '(* Boundary before any private validation certificate exists. *)\n'
  '    val _ = (!test_v2_probe) "preflight"\n'
  '    val _ = current ()')
# Fixture-only staged injection, after both actual owner/aggregate debits.
# The owner calls this on staged source; no product flag or API is added.
def inject_exact_index_steps(source):
    old = '''    fun step (Meter {work,aggregate,...}) () = let
      val Work {index,index_limit,...} = !work
      val Work {index=total,index_limit=total_limit,...} = !aggregate
      val _ = if 1 > index_limit- !index then
        raise CodecFailure (Resource "index work")
        else index := !index+1
    in if PolyML.pointerEq(index,total) then ()
       else if 1 > total_limit- !total then
         raise CodecFailure (Resource "index work")
       else total := !total+1 end'''
    new = '''    val test_exact_index_step_remaining = ref 0
    fun step (Meter {work,aggregate,...}) () = let
      val Work {index,index_limit,...} = !work
      val Work {index=total,index_limit=total_limit,...} = !aggregate
      val _ = if 1 > index_limit- !index then
        raise CodecFailure (Resource "index work")
        else index := !index+1
      val _ = if PolyML.pointerEq(index,total) then ()
       else if 1 > total_limit- !total then
         raise CodecFailure (Resource "index work")
       else total := !total+1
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
  '                symbols_available () then let\n'
  '                  val _ = test_v2_evict_symbols := false\n'
  '                  val V2Syntax.Meter {scratch,...} = meter\n'
  '                  val amount = V2Syntax.scratch_limit- !scratch+1\n'
  '                  val _ = V2Syntax.reserve meter amount\n'
  '                  val _ = if not (symbols_available ()) andalso\n'
  '                    !symbol_charge=0 then () else\n'
  '                    raise Fail "forced symbol eviction did not clear"\n'
  '                  val _ = test_v2_evictions := !test_v2_evictions+1\n'
  '                in V2Syntax.release meter amount end else ()\n'
  '              val _ = #activate graph i\n'
  '              val _ = check_current ()')
# Fixture-only forcing of optional-memo fallback, with no production flag.
replace_once('val _ = if count=0 orelse\n'
  '      count>(V2Syntax.scratch_limit-64) div 16 orelse',
  'val _ = if !test_disable_atom_hash orelse count=0 orelse\n'
  '      count>(V2Syntax.scratch_limit-64) div 16 orelse')
# New writer fault/copy seams stay inside this isolated staged module.
replace_once('    val scratch_limit = 33554432',
  '    val test_render_capacity = ref (NONE : int option)\n'
  '    val test_render_copy_probe = ref\n'
  '      (fn (_ : string * string) => ())\n'
  '    val scratch_limit = 33554432')
replace_once('          val buffer = CharArray.array(goal_length,#"\\000")',
  '          val goal_length = case !test_render_capacity of\n'
  '              NONE => goal_length | SOME count => count\n'
  '          val buffer = CharArray.array(goal_length,#"\\000")')
replace_once('            val _ = CharArray.copyVec\n'
  '              {src=text,dst=buffer,di= !position}',
  '            val _ = (!test_render_copy_probe) ("before",text)\n'
  '            val _ = CharArray.copyVec\n'
  '              {src=text,dst=buffer,di= !position}\n'
  '            val _ = (!test_render_copy_probe) ("after",text)')
# Private admission probes exercise the real protected fee/store scope.
replace_once('val admitted = V2Syntax.optional_cells meter 1 32',
  'val admitted = not (!test_symbol_no_fill) andalso\n'
  '            V2Syntax.optional_cells meter 1 32')
replace_once('              val proof = SymbolCertificate(scope,i)\n'
  '              val _ = check_current ()',
  '              val _ = (!test_symbol_probe) "fee"\n'
  '              val proof = SymbolCertificate(scope,i)\n'
  '              val _ = (!test_symbol_probe) "built"\n'
  '              val _ = check_current ()')
replace_once('val _ = #activate graph i\n'
  '              val _ = check_current ()',
  'val _ = test_symbol_activations := !test_symbol_activations+1\n'
  '              val _ = #activate graph i\n'
  '              val _ = check_current ()')
replace_once('current=check_current,close=close_symbols,'
  'view=view,arena=arena}',
  'current=check_current,close=close_symbols,view=view,arena=arena,\n'
  '        test_charge=fn () => !symbol_charge,\n'
  '        test_generation=fn () => !symbol_generation,\n'
  '        test_cached=fn i => Option.isSome (cached_symbol i),\n'
  '        test_activate=activate,test_count=proposed,\n'
  '        test_uncached=fn i => (check_current ();\n'
  '          test_symbol_activations := !test_symbol_activations+1;\n'
  '          #activate graph i; check_current ())}')
# Numeric counter hooks are fixture-only; product helper has no test flags.
replace_once('  fun new_uniform_counter features total =\n',
  '  val test_uniform_enabled = ref true\n'
  '  val test_uniform_created = ref 0\n'
  '  val test_uniform_promoted = ref 0\n'
  '  fun new_uniform_counter features total =\n')
replace_once('    ref (NumericUniform {features=features,total=total})',
  '    (test_uniform_created := !test_uniform_created+1;\n'
  '     ref (NumericUniform {features=features,total=total}))')
replace_once('      else let\n'
  '        val table = foldl (fn (f,t) => dadd f (ref prior_total) t)',
  '      else let\n'
  '        val _ = test_uniform_promoted := !test_uniform_promoted+1\n'
  '        val table = foldl (fn (f,t) => dadd f (ref prior_total) t)')
replace_once('else if uniform then',
  'else if uniform andalso !test_uniform_enabled then')
replace_once('  datatype numeric_counter =',
  '  val test_counter_tree = ref false\n'
  '  val test_counter_promotions = ref 0\n'
  '  val test_counter_frequency_owned = ref false\n'
  '  val test_counter_rebuild_probe = ref (fn () => ())\n'
  '  val test_counter_cleanup = ref ([] : (int * int) list)\n'
  '  fun test_counter_scratch NONE = 0\n'
  '    | test_counter_scratch '
  '(SOME (V2Syntax.Meter {scratch,...})) = !scratch\n'
  '  datatype numeric_counter =')
replace_once('  type count_hint_pool =',
  '  val test_hint_hits = ref 0\n'
  '  val test_hint_writes = ref 0\n'
  '  val test_hint_reclaims = ref 0\n'
  '  val test_hint_publish = ref (fn () => ())\n'
  '  type count_hint_pool =')
replace_once('(n:= !n+1;true)',
  '(test_hint_hits:= !test_hint_hits+1;n:= !n+1;true)')
replace_once('    val saved=SOME cell\n',
  '    val _ = test_hint_writes:= !test_hint_writes+1\n'
  '    val saved=SOME cell\n')
replace_once('    val _ = Array.update(keys,i,f)\n',
  '    val _ = Array.update(keys,i,f)\n'
  '    val _ = (!test_hint_publish) ()\n')
replace_once('(#enabled pool:=false;finish_numeric_hints pool meter visit)',
  '(test_hint_reclaims:= !test_hint_reclaims+1;\n'
  '       #enabled pool:=false;finish_numeric_hints pool meter visit)')
replace_once('fun move (f,n,()) = let\n',
  'fun move (f,n,()) = let\n'
  '          val _ = (!test_counter_rebuild_probe) ()\n')
replace_once('(set_numeric_core counter replacement;\n'
  '                 V2Syntax.release meter release)',
  '(set_numeric_core counter replacement; V2Syntax.release meter release;\n'
  '                 test_counter_promotions := !test_counter_promotions+1)')
replace_once('(SOME meter) (#current proofs) ctx table',
  '(if !test_counter_tree then NONE else SOME meter) '
  '(#current proofs) ctx table')
replace_once('in increment_numeric_counter meter cells f end',
  'in increment_numeric_counter meter cells f;\n'
  '                    (case numeric_core cells of NumericBuckets _ =>\n'
  '                       test_counter_frequency_owned := true\n'
  '                     | _ => ()) end')
replace_once('          val cell=increment_numeric_cell reclaim (SOME meter) counter f\n',
  '          val cell=increment_numeric_cell reclaim (SOME meter) counter f\n'
  '          val _=case numeric_core counter of NumericBuckets _ =>\n'
  '            test_counter_frequency_owned:=true | _=>()\n')
replace_once('fun restore_checked meter current ctx table =\n',
  'fun restore_checked meter current ctx table =\n')
replace_once('    val restore_fuel = case !shared_restore',
  '    val _ = test_counter_frequency_owned := false\n'
  '    val test_counter_initial = test_counter_scratch meter\n'
  '    val restore_fuel = case !shared_restore')
replace_once('            val _ = close_counters ()\n',
  '            val _ = close_counters ()\n'
  '            val _ = test_counter_cleanup :=\n'
  '              (test_counter_initial,test_counter_scratch meter)::\n'
  '              !test_counter_cleanup\n')
# Observe only actual completed-workspace release; never export row arrays.
replace_once('  fun decode_v2_owner_source certify source prepared = let',
  '  val test_workspace_keep = ref false\n'
  '  val test_workspace_drops = ref\n'
  '    ([] : (int * int * int * int * int * int * int) list)\n'
  '  fun test_workspace_scratch (V2Syntax.Meter {scratch,...}) = !scratch\n'
  '  fun decode_v2_owner_source certify source prepared = let')
replace_once('      val _ = release_rows array_bytes',
  '      val test_before = test_workspace_scratch meter\n'
  '      val _ = if !test_workspace_keep then ()\n'
  '        else release_rows array_bytes\n'
  '      val test_after = test_workspace_scratch meter\n'
  '      val _ = test_workspace_drops :=\n'
  '        (nb,nd,Vector.length atoms,Vector.length descriptors,\n'
  '         array_bytes,test_before,test_after):: !test_workspace_drops\n'
  '      val _ = (!test_v2_probe) "workspace-after"')
s = inject_exact_index_steps(s)
# Record semantic demands inside the shared graph, not a parallel oracle.
replace_once('  datatype graph_field = Text of string | Index of int',
  '  val test_refs_event = ref (fn (_ : string * int) => ())\n'
  '  val test_refs_text = ref false\n'
  '  val test_refs_formats = ref 0\n'
  '  datatype graph_field = Text of string | Index of int')
start = s.index('  fun new_recipe_graph live arities fuel descriptors')
finish_text = '      arities=arities_for} end'
finish = s.index(finish_text, start) + len(finish_text)
graph = s[start:finish]
def graph_replace(old, new):
    global graph
    assert graph.count(old) == 1, old
    graph = graph.replace(old, new)
graph_replace('fun charge () = spend_expansion fuel 1',
  'fun charge () = ((!test_refs_event) ("expansion",1);\n'
  '      spend_expansion fuel 1)')
graph_replace('fun index_charge () = spend_index fuel 1',
  'fun index_charge () = ((!test_refs_event) ("index",1);\n'
  '      spend_index fuel 1)')
graph_replace('fun field_index (Text value) = nat value\n'
  '      | field_index (Index n) = if n >= 0 then n else raise Fail "integer"',
  'fun field_index field = let\n'
  '      val _ = (!test_refs_event) ("reference",0)\n'
  '    in case field of Text value => nat value\n'
  '      | Index n => if n >= 0 then n else raise Fail "integer" end')
s = s[:start] + graph + s[finish:]
replace_once('fun number i = Index i',
  'fun number i = if !test_refs_text then\n'
  '        (test_refs_formats := !test_refs_formats+1;\n'
  '         Text (Int.toString i)) else Index i')
# Test-only old-format control and emission callback. No production flag.
replace_once('val decimal_text_table = Vector.tabulate (256,Int.toString)',
  'val test_decimal_plain = ref false\n'
  'val test_decimal_probe = ref (fn (_ : int) => ())\n'
  'val test_decimal_hits = ref 0\n'
  'val test_decimal_formats = ref 0\n'
  'val decimal_text_table = Vector.tabulate (256,Int.toString)')
replace_once('fun decimal_text n =\n'
  '  if n >= 0 andalso n < Vector.length decimal_text_table then\n'
  '    Vector.sub(decimal_text_table,n)\n'
  '  else Int.toString n',
  'fun decimal_text n = let\n'
  '  val _ = (!test_decimal_probe) n\n'
  'in if not (!test_decimal_plain) andalso\n'
  '    n >= 0 andalso n < Vector.length decimal_text_table then\n'
  '    (test_decimal_hits := !test_decimal_hits+1;\n'
  '     Vector.sub(decimal_text_table,n))\n'
  '  else (test_decimal_formats := !test_decimal_formats+1;\n'
  '    Int.toString n) end')
# Retained-cache controls exist only in the isolated fixture.
replace_once('fun register_premises premises premise_ids = foldl',
  'val test_retained_probe = ref (fn (_ : string) => ())\n'
  'fun register_premises premises premise_ids = foldl')
replace_once('(fn (p, (ids, n)) => if dmem p ids then (ids, n)',
  '(fn (p, (ids, n)) => if ((!test_retained_probe) (identity_text p); dmem p ids) '
  'then (ids, n)')
replace_once('fun with_retained_registration meter count source_ids action =',
  'val test_retained_plain = ref false\n'
  '  val test_retained_closed = ref ([] : (int * int) list)\n'
  '  val test_retained_begin = ref (fn () => ())\n'
  '  val test_retained_rows = ref '
  '(fn (_ : int * int vector * string list) => ())\n'
  '  fun with_retained_registration meter count source_ids action =')
replace_once('val enabled = count>0 andalso',
  'val enabled = not (!test_retained_plain) andalso count>0 andalso')
replace_once('    fun plain _ _ = register_premises\n',
  '    fun plain _ _ = register_premises\n'
  '    val V2Syntax.Meter {scratch,...} = meter\n'
  '    val initial = !scratch-(if enabled then 8*count+1024 else 0)\n')
replace_once('            val seen = Array.array(count,false)\n',
  '            val _ = (!test_retained_begin) ()\n'
  '            val seen = Array.array(count,false)\n')
replace_once('              val ids = source_ids row\n',
  '              val ids = source_ids row\n'
  '              val _ = (!test_retained_rows)\n'
  '                (row,ids,map identity_text expected)\n')
replace_once('    val _ = if enabled then '
  'V2Syntax.release meter (8*count+1024) else ()\n',
  '    val _ = if enabled then V2Syntax.release meter (8*count+1024) '
  'else ()\n'
  '    val _ = if enabled then test_retained_closed :=\n'
  '      (initial,!scratch):: !test_retained_closed else ()\n')
# The production bulk helper is exercised directly and through public decode.
bulk_start=s.index('  fun retained_bulk_bytes rows = let')
bulk_stop=s.index('  fun active_bulk_bytes rows = let',bulk_start)
bulk_front,bulk_tail=s[:bulk_start],s[bulk_stop:]
s=s[bulk_start:bulk_stop]
replace_once('  fun retained_bulk_bytes rows = let',
  '  val test_bulk_plain = ref false\n'
  '  val test_bulk_uses = ref 0\n'
  '  val test_bulk_probe = ref (fn (_ : string) => ())\n'
  '  fun retained_bulk_bytes rows = let')
replace_once('if not (V2Syntax.optional_cells meter (charge-32) 1)',
  'if !test_bulk_plain orelse\n'
  '         not (V2Syntax.optional_cells meter (charge-32) 1)')
replace_once('          val State {lineage,epoch,...} = empty ctx',
  '          val _ = test_bulk_uses := !test_bulk_uses+1\n'
  '          val _ = (!test_bulk_probe) "begin"\n'
  '          val State {lineage,epoch,...} = empty ctx')
replace_once('              val next = admitted_entry obs decision',
  '              val _ = (!test_bulk_probe) "entry"\n'
  '              val next = admitted_entry obs decision')
replace_once('        in State {context=ctx,lineage=lineage,epoch=epoch,',
  '          val _ = (!test_bulk_probe) "frozen"\n'
  '        in State {context=ctx,lineage=lineage,epoch=epoch,')
s=bulk_front+s+bulk_tail
# Independent original captured writer; no production oracle flag.
reference = Path(sys.argv[2]).read_text()
reference = reference.replace('fun captured_goal_text_budgeted_with',
  'fun test_original_captured_goal_text_budgeted_with',1)
probes = '''val test_typed_frame_enabled = ref false
val test_typed_frames = ref ([] : (string*int) list)
val test_typed_step = ref (fn () => ())
val test_typed_keys_enabled = ref false
val test_typed_keys_result = ref (NONE : bool option)
fun test_typed_frame tag length =
  if !test_typed_frame_enabled then
    test_typed_frames := (tag,length):: !test_typed_frames else ()
'''
step = 'then (reserve 64; used := !used+1)'
replacement = 'then (reserve 64; used := !used+1; (!test_typed_step) ())'
assert reference.count(step)==1
reference = reference.replace(step,replacement)
assert reference.count('  in sequence tag fields end\n')==1
reference = reference.replace('  in sequence tag fields end\n',
  '  in test_typed_frame tag length; sequence tag fields end\n')
start = s.index('fun captured_goal_with')
stop = s.index('\nfun captured_goal_text_with',start)
current = s[start:stop]
assert current.count(step)==1
current = current.replace(step,replacement)
frame = '    val _ = cells (count fields 4)\n  in length end\n'
assert current.count(frame)==1
current = current.replace(frame,
  '    val _ = cells (count fields 4)\n'
  '  in test_typed_frame tag length; length end\n')
key_probe = '''  val _ = if not (!test_typed_keys_enabled) then () else let
    val name = {Thy="task18_private_intern_keys",Name="same"}
    val (table,first) = KernelSig.insert (name,()) KernelSig.empty_table
    val (table,_) = KernelSig.retire_name name table
    val (_,second) = KernelSig.insert (name,()) table
    fun wire id = OutputConst
      (KernelSig.seg_of id,KernelSig.name_of id,3)
    val result = KernelSig.epoch_of first<>KernelSig.epoch_of second
      andalso type_key_compare(TO(first,[1,2]),TO(second,[1,2]))<>EQUAL
      andalso term_key_compare(Const(first,3),Const(second,3))<>EQUAL
      andalso output_key_compare(wire first,wire second)=EQUAL
      andalso output_key_compare(OutputBound(0,1),OutputBound(0,2))<>EQUAL
      andalso output_key_compare(OutputType("s","n",[1,2]),
        OutputType("s","n",[2,1]))<>EQUAL
      andalso output_key_compare(OutputVar "0",OutputFree("0",0))<>EQUAL
      andalso output_key_compare(OutputApply(1,2),OutputAbs(1,2))<>EQUAL
  in test_typed_keys_result := SOME result end
'''
key_anchor = '  val types = dense_store ()\n'
assert current.count(key_anchor)==1
current = current.replace(key_anchor,key_probe+key_anchor)
s = s[:start]+probes+reference+'\n'+current+s[stop:]
# Private controls for the exact matcher; no production API or flags.
match_globals = '''type match_stats =
  {reads:int,emits:int,adopted:int,attempts:int,steps:int,need:int,
   normalized_steps:int,balanced:bool}
val test_match_enabled = ref true
val test_match_room = ref (NONE : int option)
val test_match_visit_limit = ref (NONE : int option)
val test_match_corruption = ref 0
val test_match_reads = ref 0 and test_match_emits = ref 0
val test_match_adopted = ref 0 and test_match_attempts = ref 0
val test_match_steps = ref 0 and test_match_need = ref 0
val test_match_captured_steps = ref 0 and test_match_normalized_steps = ref 0
val test_match_balanced = ref true
val test_match_probe = ref (fn (_ : string) => ())
fun test_match_snapshot () : match_stats =
  {reads= !test_match_reads,emits= !test_match_emits,
   adopted= !test_match_adopted,attempts= !test_match_attempts,
   steps= !test_match_steps,need= !test_match_need,
   normalized_steps= !test_match_normalized_steps,
   balanced= !test_match_balanced}
val test_match_report = ref (test_match_snapshot ())
'''
replace_once('structure CapturedGraph = struct',
  match_globals+'structure CapturedGraph = struct')
replace_once('  open CapturedGraph\n',
  '  open CapturedGraph\n'
  '  val _ = test_match_reads := !test_match_reads+1\n'
  '  val _ = (!test_match_probe) "read"\n')
replace_once('  fun emit_text () = let\n',
  '  fun emit_text () = let\n'
  '  val _ = test_match_emits := !test_match_emits+1\n'
  '  val _ = (!test_match_probe) "emit"\n')
replace_once('(if untouched andalso compatibility=now andalso',
  '(if !test_match_enabled andalso untouched andalso\n'
  '                            compatibility=now andalso')
replace_once('      fun captured_binding authorized binding (fact:fact) = let',
  '      fun captured_binding_owned authorized binding (fact:fact) = let\n'
  '        val _ = test_match_attempts := !test_match_attempts+1\n')
replace_once('              val authority = CapturedBindingAuthority\n',
  '              val _ = (!test_match_probe) "adapter-setup"\n'
  '              val authority = CapturedBindingAuthority\n')
replace_once('              fun backend cookie (reader:captured_reader) = let',
  '              fun backend cookie (reader:captured_reader) = let\n'
  '                val _ = test_match_normalized_steps :=\n'
  '                  !test_match_captured_steps\n'
  '                val _ = (!test_match_probe) "normalized"\n')
replace_once('                val cells = (charge+63) div 64\n',
  '                val cells = (charge+63) div 64\n'
  '                val _ = test_match_need := charge\n')
replace_once('fun step () = (#step reader (); V2Syntax.step meter ())',
  'fun step () = (#step reader (); V2Syntax.step meter ();\n'
  '              test_match_steps := !test_match_steps+1;\n'
  '              (!test_match_probe) "match-step")')
replace_once('captured_goal_with (SOME(backend cookie))\n'
  '                    {visits= #visits captured_identity_limits,',
  'captured_goal_with (SOME(backend cookie))\n'
  '                    {visits=(case !test_match_visit_limit of\n'
  '                       NONE => #visits captured_identity_limits\n'
  '                     | SOME n => n),')
replace_once('''      val _ = current ()
      val _ = #memo fact := Adopted {statement=statement,identity=identity}
''', '''      val _ = (!test_match_probe) "before-publish"
      val _ = current ()
      val _ = #memo fact := Adopted {statement=statement,identity=identity}
      val _ = test_match_adopted := !test_match_adopted+1
      val _ = (!test_match_probe) "published"
''')
proof_rewrite = '''fun test_match_rewrite
    (CapturedBindingMatch {scope,authority,context,environment,generation,
      theorem,memo,cookie,name,descriptor,goal,statement,identity}) =
  let val mode = !test_match_corruption in CapturedBindingMatch
    {scope=if mode=1 then ref () else scope,
     authority=if mode=7 then CapturedBindingAuthority
       {scope=ref (),descriptor=descriptor,context=context} else authority,
     context=context,environment=environment,
     generation=if mode=8 then generation+1 else generation,
     theorem=if mode=3 then REFL boolSyntax.T else theorem,
     memo=memo,cookie=if mode=2 then ref () else cookie,
     name=if mode=4 then name^"!" else name,
     descriptor=if mode=5 then descriptor+1 else descriptor,
     goal=if mode=6 then goal+1 else goal,
     statement=statement,identity=identity} end
'''
replace_once('(* A namespace value object is the exact runtime binding,',
  proof_rewrite+'(* A namespace value object is the exact runtime binding,')
replace_once('                     cookie=cookie,proof=proof}',
  '                     cookie=cookie,proof=test_match_rewrite proof}')
wrapper = '''      fun captured_binding authorized binding fact =
        Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
          (fn attributes => let
            val V2Syntax.Meter {scratch,...} = meter
            val initial = !scratch
            val held = case !test_match_room of NONE => 0 | SOME room =>
              Int.max(0,V2Syntax.scratch_limit-initial-room)
            val _ = V2Syntax.reserve meter held
            val outcome = Exn.capture (fn () =>
              Thread_Attributes.with_attributes attributes (fn _ =>
                captured_binding_owned authorized binding fact)) ()
            val _ = V2Syntax.release meter held
            val _ = test_match_balanced :=
              (!test_match_balanced andalso !scratch=initial)
          in Exn.release outcome end)
'''
replace_once('''      val outcome=Exn.capture(fn()=>
        (allocate_arities();allocate_scopes();check_current();
''', wrapper+'''      val outcome=Exn.capture(fn()=>
        (allocate_arities();allocate_scopes();check_current();
''')
# Count both original/current step probes without altering their guards.
step_probe = 'then (reserve 64; used := !used+1; (!test_typed_step) ())'
assert s.count(step_probe)==2
s = s.replace(step_probe,
  'then (reserve 64; used := !used+1;\n'
  '  test_match_captured_steps := !test_match_captured_steps+1;\n'
  '  (!test_typed_step) ())')
# Compact-storage controls use the actual helper text, not a second algorithm.
replace_once('structure CapturedGraph = struct',
  'val test_captured_store_probe = ref (fn (_ : string) => ())\n'
  'structure CapturedGraph = struct')
replace_once('      val next = Array.array(next_capacity,NONE)\n',
  '      val next = Array.array(next_capacity,NONE)\n'
  '      val _ = (!test_captured_store_probe) "dense-allocated"\n')
replace_once('      val _ = Array.copy {src=old,dst=next,di=0}\n',
  '      val _ = Array.copy {src=old,dst=next,di=0}\n'
  '      val _ = (!test_captured_store_probe) "dense-copied"\n')
replace_once('    in values := next end\n',
  '    in values := next;\n'
  '       (!test_captured_store_probe) "dense-swapped" end\n')
replace_once('''    val _ = if Array.length (!values)=0 then
      values := Array.array(64,NONE) else ()
''', '''    val _ = if Array.length (!values)=0 then
      (values := Array.array(64,NONE);
       (!test_captured_store_probe) "ring-initialized") else ()
''')
helper_start = s.index("  type 'a dense_store =")
assert s.count(key_probe)==1
helper_stop = s.index(key_probe,helper_start)
helper = s[helper_start:helper_stop]
# Every declaration above is copied byte-exact from the staged product.
store_fixture = '''structure CapturedStoresFixture = struct
  val visits = 70
  val probes = ref 0
  fun step () = probes := !probes+1
''' + helper + '''
  fun capacity ({values,...}:'a dense_store) = Array.length (!values)
  fun rejected action = case Exn.capture action () of
      Exn.Exn (CodecFailure (Internal _)) => true | _ => false
  fun dense () = let
    val data = dense_store ()
    fun append i = dense_append(data,i,1000+i)
    fun prefix n = List.all (fn i => dense_sub(data,i)=1000+i)
      (List.tabulate(n,fn i => i))
    val initial = capacity data=0
    val _ = List.app append (List.tabulate(16,fn i => i))
    val first = capacity data=16 andalso prefix 16
    val _ = append 16
    val second = capacity data=32 andalso prefix 17
    val _ = List.app append (List.tabulate(16,fn i => i+17))
    val third = capacity data=64 andalso prefix 33
    val _ = List.app append (List.tabulate(32,fn i => i+33))
    val clipped = capacity data=70 andalso prefix 65
    val _ = List.app append (List.tabulate(5,fn i => i+65))
  in initial andalso first andalso second andalso third andalso clipped
    andalso prefix 70 andalso rejected (fn () => dense_sub(data,~1))
    andalso rejected (fn () => dense_sub(data,70))
    andalso rejected (fn () => dense_append(data,69,0))
    andalso rejected (fn () => dense_append(data,70,0)) end
  fun ring () = let
    val tokens = Vector.tabulate(81,fn i => ref i)
    val data = pointer_ring ()
    fun remember i = remember_pointer(data,Vector.sub(tokens,i),i)
    fun query i expected count = let
      val previous = !probes
      val actual = pointer(Vector.sub(tokens,i),data,0)
    in actual=expected andalso !probes-previous=count end
    val empty = query 0 NONE 0
    val _ = List.app remember (List.tabulate(80,fn i => i))
    val order = List.all (fn i => query i (SOME i) (80-i))
      (List.tabulate(64,fn i => i+16))
    val evicted = List.all (fn i => query i NONE 64)
      (List.tabulate(16,fn i => i))
    val unchanged = query 50 (SOME 50) 30 andalso
      query 79 (SOME 79) 1 andalso query 50 (SOME 50) 30
    val _ = remember 80
  in empty andalso order andalso evicted andalso unchanged andalso
    query 80 (SOME 80) 1 andalso query 16 NONE 64 andalso
    query 17 (SOME 17) 64 end
  fun faults () = let
    fun one event interrupt = let
      val data = dense_store ()
      val _ = List.app (fn i => dense_append(data,i,i))
        (List.tabulate(16,fn i => i))
      val fired = ref false
      val _ = test_captured_store_probe := (fn actual =>
        if actual=event andalso not (!fired) then
          (fired := true;
           if interrupt then raise Interrupt else raise Fail "dense probe")
        else ())
      val result = Exn.capture (fn () => dense_append(data,16,16)) ()
      val _ = test_captured_store_probe := (fn _ => ())
      val stopped = case result of Exn.Exn Interrupt => interrupt
        | Exn.Exn (Fail "dense probe") => not interrupt | _ => false
      val retained = List.all (fn i => dense_sub(data,i)=i)
        (List.tabulate(16,fn i => i))
      val _ = dense_append(data,16,16)
    in !fired andalso stopped andalso retained andalso
      capacity data=32 andalso dense_sub(data,16)=16 end
    fun ring_fault () = let
      val data = pointer_ring ()
      val token = ref 1
      val fired = ref false
      val _ = test_captured_store_probe := (fn event =>
        if event="ring-initialized" then
          (fired := true; raise Interrupt) else ())
      val result = Exn.capture (fn () => remember_pointer(data,token,1)) ()
      val _ = test_captured_store_probe := (fn _ => ())
      val empty = pointer(token,data,0)=NONE
      val _ = remember_pointer(data,token,1)
    in !fired andalso (case result of Exn.Exn Interrupt => true | _ => false)
      andalso empty andalso pointer(token,data,0)=SOME 1 end
  in List.all (fn event => one event true andalso one event false)
    ["dense-allocated","dense-copied","dense-swapped"] andalso
    ring_fault () end
''' + '''end
fun test_captured_dense () = CapturedStoresFixture.dense ()
fun test_captured_ring () = CapturedStoresFixture.ring ()
fun test_captured_store_faults () = CapturedStoresFixture.faults ()
fun test_set_captured_store_probe probe = test_captured_store_probe := probe
'''
assert s.endswith('end\n')
s = s[:-4]+store_fixture+'end\n'
# Private CRC staging probes; no production API or product flags.
def crc_replace(old,new):
    global s
    assert s.count(old)==1,(s.count(old),old)
    s=s.replace(old,new)
crc_replace(
    'type native_crc32_backend =',
    'val crc_test_disabled = ref false\nval crc_test_paths = ref ('
    'NONE : string list option)\nval crc_test_probe = ref (fn (_ :'
    ' string * int) => ())\nval crc_test_session = ref\n  (NONE : F'
    'oreign.Memory.volatileRef option)\nval crc_test_allocs = ref '
    '0 and crc_test_frees = ref 0\nval crc_test_live = ref 0 and c'
    'rc_test_peak = ref 0\nval crc_test_calls = ref 0 and crc_test'
    '_sml = ref 0\nval crc_test_denied = ref 0 and crc_test_gets ='
    ' ref 0\nfun crc_test_alloca (amount,action) = let\n  val enter'
    'ed = ref false\n  val outcome = Exn.capture (fn () =>\n    For'
    'eign.Memory.alloca(amount,fn buffer =>\n      (entered := tru'
    'e;\n       crc_test_allocs := !crc_test_allocs+1;\n       crc_'
    'test_live := !crc_test_live+1;\n       crc_test_peak := Int.m'
    'ax(!crc_test_peak,!crc_test_live);\n       (!crc_test_probe)('
    '"allocated",Word.toInt amount);\n       action buffer))) ()\n '
    ' (* Underlying alloca has completed its real free before thi'
    's observation. *)\n  val _ = if !entered then\n    (crc_test_f'
    'rees := !crc_test_frees+1;\n     crc_test_live := !crc_test_l'
    'ive-1) else ()\nin Exn.release outcome end\n\ntype native_crc32'
    '_backend =')
crc_replace(
    '  val session = Foreign.Memory.volatileRef 0w0',
    '  val session = Foreign.Memory.volatileRef 0w0\n  val _ = crc'
    '_test_session := SOME session')
crc_replace(
    'fun native_crc32_paths () = let',
    'fun native_crc32_paths_actual () = let')
crc_replace(
    'fun native_crc32_resolve () = let',
    'fun native_crc32_paths () = case !crc_test_paths of\n    NONE'
    ' => native_crc32_paths_actual () | SOME paths => paths\nfun n'
    'ative_crc32_resolve () = let')
crc_replace(
    'val native_crc32_provider = new_native_crc32_provider native'
    '_crc32_resolve',
    'val native_crc32_provider = new_native_crc32_provider native'
    '_crc32_resolve\nval crc_test_default_session = valOf (!crc_te'
    'st_session)\nfun crc_test_choose () =\n  (crc_test_gets := !cr'
    'c_test_gets+1;\n   if !crc_test_disabled then NONE else #get '
    'native_crc32_provider ())\n')
crc_replace(
    'Foreign.Memory.alloca (Word.fromInt amount,fn buffer => let',
    'crc_test_alloca (Word.fromInt amount,fn buffer => let')
crc_replace(
    '            (Foreign.Memory.set8(buffer,Word.fromInt i,',
    '            ((!crc_test_probe)("copy",i);\n             Forei'
    'gn.Memory.set8(buffer,Word.fromInt i,')
crc_replace(
    '          val result = #update backend (Word32.toLargeInt cr'
    'c,buffer,amount)',
    '          val _ = (!crc_test_probe)("call",amount)\n         '
    ' val result = #update backend (Word32.toLargeInt crc,buffer,'
    'amount)\n          val _ = crc_test_calls := !crc_test_calls+'
    '1\n          val _ = (!crc_test_probe)("called",amount)')
crc_replace(
    '    in if not (optional_cells meter (fee-32) 1) then NONE el'
    'se let',
    '    in if not (optional_cells meter (fee-32) 1) then\n       '
    ' (crc_test_denied := !crc_test_denied+1; NONE) else let')
crc_replace(
    'case #get native_crc32_provider () of NONE => NONE',
    'case crc_test_choose () of NONE => NONE')
crc_replace(
    '      fun sml_value () = let',
    '      fun sml_value () = let\n      val _ = crc_test_sml := !'
    'crc_test_sml+1')

crc_begin=s.index('(* Optional standard-zlib provider.')
crc_end=s.index('fun native_crc32_try meter ',crc_begin)
crc_provider=s[crc_begin:crc_end]
crc_restart_tail=(
    'val saved_identity = ref (NONE : {path:string,version:string'
    '} option)\nfun identity (backend:native_crc32_backend) = #ide'
    'ntity backend\nfun prepare () = let\n  val selected = Option.m'
    'ap identity (#get native_crc32_provider ())\n  val _ = saved_'
    'identity := selected\n  val _ = crc_test_paths := SOME ["/__h'
    'ol_crc_missing_fixture__/libz.so.1"]\n  val cached = Option.m'
    'ap identity (#get native_crc32_provider ())\n  val token = Fo'
    'reign.Memory.getVolatileRef crc_test_default_session\n  val _'
    ' = print ("CRC_RESTART_SAVED native=" ^\n    Bool.toString(Op'
    'tion.isSome selected) ^ "\\n")\nin cached=selected andalso tok'
    'en=0w1 end\nfun resumed () = let\n  val cleared = Foreign.Memo'
    'ry.getVolatileRef crc_test_default_session=0w0\n  val missing'
    ' = not (Option.isSome (#get native_crc32_provider ()))\n  val'
    ' _ = crc_test_paths := NONE\n  val _ = Foreign.Memory.setVola'
    'tileRef(crc_test_default_session,0w0)\n  val backend = #get n'
    'ative_crc32_provider ()\n  val selected = Option.map identity'
    ' backend\n  val exact = case backend of NONE => not (Option.i'
    'sSome (!saved_identity))\n    | SOME backend => native_crc32_'
    'checksum backend\n        {owner="123456789",start=0,len=9}=0'
    'wxcbf43926\n  val _ = print ("CRC_RESTART_RESUMED cleared=" ^'
    ' Bool.toString cleared ^\n    " missing=" ^ Bool.toString mis'
    'sing ^ " native=" ^\n    Bool.toString(Option.isSome backend)'
    ' ^ "\\n")\nin cleared andalso missing andalso selected= !saved'
    '_identity andalso exact\nend\n')
compact_restart_tail = r"""
structure Compact = struct
structure D = hhLearnDelta
fun context () = D.context {environment=Context.snapshot(),
  compatibility="compact-restart",schema="compact-restart-features",
  facts=map(fn name=>(name,arithmeticTheory.ADD1)) ["p","alias","other"]}
val source=context()
val observation=case D.human source {subject=D.Saved "p",
  theorem=arithmeticTheory.ADD1,features=["restart","\000"],
  dependencies=SOME["p","alias","other"],original_count=3,definition=false,
  provenance="compact-restart"} of D.Verified value=>value
  | _=>raise Fail "compact restart observation"
val initial=D.empty source
val state= #state(D.add {epoch=D.epoch initial,observation=observation} initial)
val wire=D.encode_snapshot (SOME(hhAuthority.fixture "first")) state
val target=context()
val packed=ref false
val _=D.test_checked_identity_probe(fn event=>
  if event="packed-enabled" then packed:=true else ())
val (stored,stats)=D.test_checked_identity_mode true NONE (fn()=>
  D.decode_snapshot {context=target,
    authority=SOME(hhAuthority.fixture "second")} wire)
val _=D.test_checked_identity_probe(fn _=>())
val active=D.snapshot_projection stored
val view=valOf(D.projection_view target active)
val key= #identity(hd(D.view_documents view))
val text=D.identity_text key
val retained=D.encode_retained stored
fun prepare () = !packed andalso #chosen stats=1 andalso
  D.identity_literal key=NONE andalso
  D.test_match_state target "p"="available" andalso #active(D.usage active)=1
fun resumed () = let
  fun same () = D.identity_text key=text andalso
    D.identity_size key=size text andalso
    D.identity_compare(key,D.test_checked_identity_key text)=EQUAL andalso
    D.encode_retained stored=retained
  val initial=same()
  val _=Context.restore(Context.snapshot())
  val stale=not(Option.isSome(D.projection_view target active))
in initial andalso stale andalso same() end
end
"""
p.with_name('CRCProviderRestart.sml').write_text(
    'structure CRCProviderRestart = struct\n'+crc_provider+
    crc_restart_tail+compact_restart_tail+'\nend\n')

"""Only staged fixture controls; no product flag or public API."""
def inject(source):
    def replace(a,b):
        nonlocal source
        assert source.count(a)==1,(a[:80],source.count(a))
        source=source.replace(a,b,1)
    replace('  datatype numeric_counter =',
        '  val test_active_numeric_live = ref 0\n'
        '  datatype numeric_counter =')
    replace('  fun active_bulk_bytes rows = let',
        '  val test_active_enabled = ref false\n'
        '  val test_active_attempts = ref 0\n'
        '  val test_active_admitted = ref 0\n'
        '  val test_active_balanced = ref true\n'
        '  val test_active_builder_probe = ref (fn (_ : string) => ())\n'
        '  fun active_bulk_bytes rows = let')
    replace('  fun active_bulk meter ctx (rows:checked_row list)',
        '  fun test_active_impl meter ctx (rows:checked_row list)')
    # Limit events to the actual active helper, avoiding old retained controls.
    replace('(set_numeric_core counter replacement; V2Syntax.release meter release;\n'
            '                 test_counter_promotions := '
            '!test_counter_promotions+1)',
            'let val old_charge = case numeric_core counter of\n'
            '                  NumericBuckets {charge,...} => charge\n'
            '                | _ => 0\n'
            '                val new_charge = case replacement of\n'
            '                  NumericBuckets {charge,...} => charge\n'
            '                | _ => 0\n'
            '              in set_numeric_core counter replacement;\n'
            '                 V2Syntax.release meter release;\n'
            '                 test_active_numeric_live :=\n'
            '                   !test_active_numeric_live+\n'
            '                   new_charge-old_charge;\n'
            '                 test_counter_promotions :=\n'
            '                   !test_counter_promotions+1 end')
    replace('| SOME meter => V2Syntax.release meter charge end',
            '| SOME meter => (V2Syntax.release meter charge;\n'
            '        test_active_numeric_live :=\n'
            '          !test_active_numeric_live-charge) end')
    start=source.index('  fun test_active_impl ')
    stop=source.index('  fun restore_checked_with',start)
    fragment=source[start:stop]
    def local(a,b):
        nonlocal fragment
        assert fragment.count(a)==1,(a,fragment.count(a))
        fragment=fragment.replace(a,b,1)
    local('          val State {lineage,epoch,...} = empty ctx',
        '          val _ = test_active_admitted := !test_active_admitted+1\n'
        '          val _ = (!test_active_builder_probe) "begin"\n'
        '          val State {lineage,epoch,...} = empty ctx')
    local('                  incidences := !incidences+obsinc\n'
          '              in () end',
          '                  incidences := !incidences+obsinc\n'
          '                val _ = (!test_active_builder_probe) "entry"\n'
          '              in () end')
    local('            (rev (!documents))\n        in State',
          '            (rev (!documents))\n'
          '          val _ = (!test_active_builder_probe) "frozen"\n        in State')
    source=source[:start]+fragment+source[stop:]
    wrapper='''  fun active_bulk meter ctx rows register update update_df finish_hints = let
    val V2Syntax.Meter {scratch,...} = meter
    val initial = !scratch
    val numeric_initial = !test_active_numeric_live
    val _ = test_active_attempts := !test_active_attempts+1
    val result = Exn.capture (fn () => test_active_impl meter ctx rows
      register update update_df finish_hints) ()
    val _ = test_active_balanced :=
      (!test_active_balanced andalso
       !scratch=initial+ !test_active_numeric_live-numeric_initial)
  in Exn.release result end

'''
    replace('  fun restore_checked_with\n',
            wrapper+'  fun restore_checked_with\n')
    replace('                  if Vector.length descriptors=1 andalso',
            '                  if !test_active_enabled andalso\n'
            '                    Vector.length descriptors=1 andalso')
    return source

s=inject(s)
# Historical checks exercise the ordinary Text fallback; the compact checks
# below explicitly select the new private representation.
s=s.replace('val codec_restore_noop =',
    'val test_compact_enabled = ref false\nval codec_restore_noop =',1)
anchor='Codec.V2Syntax.prepare_with compact_allowed'
assert s.count(anchor)==1
s=s.replace(anchor,'Codec.V2Syntax.prepare_with\n'
    '          (compact_allowed andalso !test_compact_enabled)',1)
import runpy
s=runpy.run_path(sys.argv[3])['inject'](s)
# Source-index controls exist only in the isolated fixture.
start=s.index('  fun source_keys_bulk meter ')
stop=s.index('  fun restore_checked_with',start)
part=s[start:stop]
part=part.replace('  fun source_keys_bulk meter ',
  '  val test_sources_enabled = ref true\n'
  '  val test_sources_room = ref (NONE : int option)\n'
  '  val test_sources_attempts = ref 0\n'
  '  val test_sources_admitted = ref 0\n'
  '  val test_sources_cleanups = ref ([] : (int * int) list)\n'
  '  val test_sources_probe = ref (fn (_ : string) => ())\n'
  '  fun source_keys_bulk_impl meter ',1)
part=part.replace('            fun pair (Observation',
  '            val _ = test_sources_admitted := !test_sources_admitted+1\n'
  '            val _ = (!test_sources_probe) "begin"\n'
  '            fun pair (Observation',1)
part=part.replace('                  SOME (target,source)',
  '                  ((!test_sources_probe) "pair"; SOME (target,source))',1)
part=part.replace(
  '          in SOME (Redblackmap.fromOrderedList observation_compare\n'
  '            (List.mapPartial pair rows)) end',
  '            val pairs = List.mapPartial pair rows\n'
  '            val _ = (!test_sources_probe) "pairs"\n'
  '            val table = Redblackmap.fromOrderedList observation_compare'
  ' pairs\n'
  '            val _ = (!test_sources_probe) "frozen"\n'
  '          in SOME table end',1)
part += '''  fun source_keys_bulk (meter as V2Syntax.Meter {scratch,...}) rows =
    if not (!test_sources_enabled) then NONE else
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn original => let
        val initial = !scratch
        val fill = case !test_sources_room of NONE => 0
          | SOME room => Int.max(0,V2Syntax.scratch_limit-initial-room)
        val _ = V2Syntax.reserve meter fill
        val _ = test_sources_attempts := !test_sources_attempts+1
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original (fn _ =>
            source_keys_bulk_impl meter rows)) ()
        val _ = test_sources_cleanups :=
          (initial+fill,!scratch):: !test_sources_cleanups
        val _ = V2Syntax.release meter fill
      in Exn.release result end)

'''
s=s[:start]+part+s[stop:]
p.write_text(s)
PYCODE
# The frozen old materializer is test-owned; no external checkout is needed.
python3 - "$stage/hhLearnDelta.sml" \
  "$here/reference/original-materializer.sml" \
  "$here/length-inject.py" \
  "$here/reference/planned-materializer-75ae.sml" \
  "$here/reference/planned-materializer-ecb.sml" <<'PYLEN'
from pathlib import Path
import runpy
import sys
p = Path(sys.argv[1])
inject = runpy.run_path(sys.argv[3])['inject']
p.write_text(inject(p.read_text(), sys.argv[2], sys.argv[4], sys.argv[5]))
PYLEN
# The scan probes exist only in this isolated build and do not expose a
# production constructor or an unmetered codec entry point.
sed '$d' "$stage/hhLearnDelta.sig" > "$stage/scan.sig"
cat >> "$stage/scan.sig" <<'SML'
  val test_captured_dense : unit -> bool
  val test_captured_ring : unit -> bool
  val test_captured_store_faults : unit -> bool
  val test_set_captured_store_probe : (string -> unit) -> unit
  val test_typed_writer : bool ->
    {visits:int,scan:IntInf.int,output:int,scratch:IntInf.int,depth:int} ->
    Term.term list * Term.term -> string * (string*int) list
  val test_typed_keys : unit -> bool
  val test_typed_interrupts : Term.term list * Term.term -> bool
  val test_bulk_mode : bool -> (unit -> 'a) -> 'a * int
  val test_bulk_set_probe : (string -> unit) -> unit
  val test_bulk_direct : int -> bool -> context -> observation list list ->
    state option * int list
  val test_bulk_balance : unit -> bool
  val test_bulk_charge : int -> int
  val test_bulk_wire : state -> string
  val test_bulk_limits :
    {observations:int,documents:int,payload:int,incidences:int} ->
    (unit -> 'a) -> 'a
  val test_refs_equivalence : unit -> bool
  val test_prechecked_layout : unit -> bool
  val test_refs_errors : unit -> bool
  val test_refs_interrupts : unit -> bool
  val test_width_boundaries : unit -> bool
  val test_refs_mode : bool -> (unit -> 'a) -> 'a * int
  val test_neutral_sharing : context -> string -> int -> bool
  val test_neutral_mode : bool -> (unit -> 'a) -> 'a * int * int
  val test_world_guard : context -> context -> int -> bool
  val test_world_certificates : context -> string -> bool
  val test_symbol_capacity : context -> string -> bool
  val test_symbol_eviction : context -> string -> bool
  val test_symbol_rollback : context -> string -> bool
  val test_symbol_async : context -> string -> bool
  val test_symbol_fence : context -> string -> bool
  val test_uniform_metered : bool -> bool
  val test_uniform_metered_faults : unit -> bool
  val test_uniform_sequence : int list list -> bool
  val test_uniform_faults : unit -> bool
  val test_uniform_ownership : unit -> bool
  val test_uniform_mode : bool -> (unit -> 'a) ->
    'a * {created:int,promoted:int}
  val test_counter_collisions : unit -> bool
  val test_counter_capacity : unit -> bool
  val test_counter_interrupt : unit -> bool
  val test_counter_mode : bool -> (unit -> 'a) -> 'a * int * bool
  val test_counter_abort : (unit -> 'a) -> bool * 'a * 'a * 'a * 'a
  val test_workspace_mode : bool -> (unit -> 'a) ->
    'a * (int * int * int * int * int * int * int) list
  val test_symbol_mode : bool -> (unit -> 'a) -> 'a * int
  val test_render_framing : unit -> bool
  val test_render_bounds : unit -> bool
  val test_render_interrupt : unit -> bool
  val test_lookup_mode : bool -> (unit -> 'a) -> 'a * int
  val test_lookup_add : bool ->
    {epoch:IntInf.int,observation:observation} -> state -> transition
  val test_lookup_limits : int -> int -> (unit -> 'a) -> 'a
  val test_lookup_order : observation -> state -> bool
  val test_lookup_failures : unit -> bool
  val test_lookup_set_probe : (unit -> unit) -> unit
  val test_length_equivalence : unit -> bool
  val test_length_trace : unit -> bool
  val test_length_limits : unit -> bool
  val test_length_interrupts : unit -> bool
  val test_planner_trace : string -> bool
  val test_planner_limits : unit -> bool
  val test_planner_interrupts : string -> bool
  val test_planner_prefixes : unit -> bool
  val test_cell_hint_sequences : unit -> bool
  val test_cell_hint_growth : unit -> bool
  val test_cell_hint_guards : unit -> bool
  val test_cell_hint_faults : unit -> bool
  val test_cell_hint_atomic : unit -> bool
  val test_ecb_planner_trace : string -> bool
  val test_ecb_planner_limits : unit -> bool
  val test_ecb_planner_interrupts : string -> bool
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
  val test_atom_hash_hits : unit -> bool
  val test_atom_hash_capacity : unit -> bool
  val test_atom_hash_eviction : unit -> bool
  val test_atom_hash_interrupt : unit -> bool
  val test_atom_hash_debits : unit -> bool
  val test_atom_hash_mode : bool -> (unit -> 'a) -> 'a * int
  val test_atom_hash_abort : (unit -> 'a) -> bool * 'a
  val test_compact_terms : string -> string -> bool
  val test_packed_mode : bool -> (unit -> 'a) -> 'a
  val test_packed_controller : unit -> bool
  val test_packed_workspace : unit -> bool
  val test_packed_programs : string -> bool
  val test_compact_materializer : string -> bool
  val test_neutral_type_nodes : string -> bool
  val test_checked_factory_refund : unit -> bool
  val test_checked_rank_order : string list -> bool
  val test_checked_rank_debit : (unit -> 'a) -> 'a * int * int
  val test_checked_rank_budget : (unit -> 'a) -> 'a
  val test_checked_rank_guard : int -> (unit -> 'a) -> 'a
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
  val test_decimal_text : int -> string
  val test_decimal_frame : string -> string
  val test_decimal_storage : unit -> int * int * int
  val test_decimal_mode : bool -> (unit -> 'a) -> 'a * (int * int)
  val test_decimal_set_probe : (int -> unit) -> unit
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
  val test_retained_equivalence : unit -> bool
  val test_retained_capacity : unit -> bool
  val test_retained_failure : unit -> bool
  val test_retained_mode : bool -> (unit -> 'a) ->
    'a * string list * (int * int) list * bool
  val test_retained_set_probe : (string -> unit) -> unit
  val test_retained_scopes : unit -> int

  type match_stats =
    {reads:int,emits:int,adopted:int,attempts:int,steps:int,need:int,
     normalized_steps:int,balanced:bool}
  val test_match_mode : bool -> int option -> (unit -> 'a) -> 'a * match_stats
  val test_match_last : unit -> match_stats
  val test_match_set_probe : (string -> unit) -> unit
  val test_match_set_limit : int option -> unit
  val test_match_set_corruption : int -> unit
  val test_match_state : context -> string -> string
  val test_match_memos : context -> string -> (string * string) option

  val test_crc_vectors : unit -> bool
  val test_crc_classifiers : unit -> bool
  type crc_stats = {allocs:int,frees:int,live:int,peak:int,calls:int,
                    sml:int,denied:int,gets:int}
  val test_crc_mode : bool -> (unit -> 'a) -> 'a * crc_stats
  val test_crc_available : unit -> bool
  val test_crc_lifecycle : unit -> bool
  val test_crc_room : unit -> bool
  val test_crc_faults : unit -> bool

  type active_builder_stats = {attempts:int,admitted:int,balanced:bool}
  val test_active_last : unit -> active_builder_stats
  val test_active_set_probe : (string -> unit) -> unit
  val test_active_charge : int -> int
  val test_active_mode : bool -> (unit -> 'a) -> 'a * active_builder_stats
  val test_active_direct : int -> bool -> context -> observation list list ->
    state option * int list

  val test_active_trace : unit -> int list
  val test_active_counter_abort : int -> int -> (unit -> 'a) -> bool * 'a

  type source_index_stats =
    {attempts:int,admitted:int,cleanups:(int * int) list}
  val test_source_index_mode : bool -> int option -> (unit -> 'a) ->
    'a * source_index_stats
  val test_source_index_last : unit -> source_index_stats
  val test_source_index_probe : (string -> unit) -> unit
  val test_source_index_values : stored ->
    (((string * string list) * (string * string list)) list) list

  type checked_identity_stats =
    {chosen:int,cleanups:(int * int * int) list}
  val test_checked_identity_mode : bool -> int option -> (unit -> 'a) ->
    'a * checked_identity_stats
  val test_checked_identity_last : unit -> checked_identity_stats
  val test_checked_identity_probe : (string -> unit) -> unit
  val test_checked_identity_stamp_budget : (unit -> 'a) -> 'a
  val test_checked_identity_owner_budget : (unit -> 'a) -> 'a
  val test_checked_identity_budget : int option -> (unit -> 'a) -> 'a
  val test_checked_identity_output : int option -> (unit -> 'a) -> 'a
  val test_checked_identity_fill_output : (unit -> 'a) -> 'a
  val test_checked_identity_key : string -> identity
  val test_checked_identity_size_parity :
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
fun test_membership_ids (State {premise_ids,...}) =
  map (identity_text o #1) (dlist premise_ids)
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
      val sentinel_rows =
        [(CodecTextKey "sentinel-a",CodecTextKey "sentinel-b",LESS)]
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
  in #document materialized d=identity_text(#key source) andalso
    atom compatibility= #compatibility source andalso
    atom schema= #schema source andalso
    subject=Option.map identity_text (#subject_fact source) andalso
    list features= #features source andalso
    map (#binding materialized) (list premises)=map identity_text ps andalso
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
  in (identity_key_text key,map #1 (dlist (#provenance e)),
      provenance,incidences) end)
    (dlist observations)
fun test_v2_retained_rows (Stored {owners,...}) =
  map (fn {part=Codec.Loaded {retained,...},...}:owner =>
    test_v2_state_rows retained) owners
fun test_v2_projection_rows stored =
  test_v2_state_rows (snapshot_projection stored)
fun test_v2_stamps (Stored {stamps,...}) =
  map (fn (_,{owner,source,origin,time}:stamp) =>
    (owner,identity_key_text source,origin,time)) (dlist stamps)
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
fun test_neutral_type_nodes wire = let
  val meter as V.Meter {scratch,work,...}=V.new_meter ()
  val arena as {types,goals,...}=V.parse meter
    {owner=wire,start=0,len=size wire}
  val view=V.materializer meter arena
  val old=V.test_original_materializer (V.new_meter ()) arena
  fun steps ()=let val Codec.Work {index,...}= !work in !index end
  fun one i=let
    val initial= !scratch
    val started=steps()
    val all= #nodes view true i
    val walked=steps()-started
    val full_fee= !scratch-initial
    val _= #release_nodes view all
    val started=steps()
    val selected= #nodes view false i
    val same_walk=steps()-started=walked
    val selected_fee= !scratch-initial
    val _= #release_nodes view selected
    val oracle= #nodes old true i
    val _= #release_nodes old oracle
    val expected=List.filter(fn n=>n<Vector.length types) oracle
    fun interrupted at=let
      val before= !scratch
      val old_probe= !V.test_length_event
      val count=ref 0
      val result=Exn.capture(fn()=>
        (V.test_length_event:=(fn(event,_)=>if event="step" then
           (count:= !count+1;if !count=at then raise Interrupt else ())
           else ());
         #nodes view false i))()
      val _=V.test_length_event:=old_probe
      val stopped=case result of Exn.Exn Interrupt=>true | _=>false
      val retry= #nodes view false i
      val _= #release_nodes view retry
    in stopped andalso !scratch=before andalso retry=expected end
    val positions=Lib.mk_set[1,IntInf.toInt walked div 2+1,
      IntInf.toInt walked]
  in all=oracle andalso selected=expected andalso same_walk andalso
    full_fee=64*length all andalso selected_fee=64*length selected andalso
    length selected<length all andalso !scratch=initial andalso
    List.all interrupted positions end
  val result=Vector.foldri(fn(i,_,ok)=>one i andalso ok) true goals
  val _= #close view ()
in result end
fun test_checked_factory_refund () = let
  fun one count=let
    val meter as V.Meter {scratch,...}=V.new_meter ()
    val charge=8192+4*(32+8*count)
    val admitted=V.optional_cells meter (charge-32) 1
    val held= !scratch=charge
    val owned=ref true
    val mode=V.CheckedTextMode
      {charge=ref charge,owned=owned,ranks=ref NONE}
    val old_probe= !test_identity_probe
    val queued=ref false
    val _=test_identity_probe:=(fn event=>
      if event="factory-refunded" andalso not(!queued) then
        (queued:=true;Thread.interrupt(Thread.self())) else ())
    val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.private_interrupts
      (fn _=>V.close_checked meter mode))()
    val _=test_identity_probe:=old_probe
    val stopped=case result of Exn.Exn Interrupt=>true | _=>false
    val _=V.close_checked meter mode
  in admitted andalso held andalso !queued andalso stopped andalso
    not(!owned) andalso !scratch=0 end
in List.all one [0,1,37] end
fun test_packed_programs wire = let
  val meter as V.Meter {scratch,...}=V.new_meter()
  val arena as {goals,bindings,documents,atoms,descriptors,...}=
    V.parse meter {owner=wire,start=0,len=size wire}
  val builder=V.new_program_builder meter (Vector.length goals)
  val view=V.materializer_with_capture (#capture builder) meter arena
  val _=V.payload_preflight meter arena view
  val _=V.source_preflight meter arena view
  val initial= !scratch
  val _= #enable builder ()
  val _=Vector.appi(fn(i,_)=> #validate_goal view i) goals
  val programs= #freeze builder ()
  val nd=Vector.length documents
  val lengths=Vector.tabulate(nd+Vector.length bindings,fn i=>
    if i<nd then #document_size view i else #binding_size view (i-nd))
  val keys={programs=programs,atoms=atoms,descriptors=descriptors,
    bindings=bindings,documents=documents,lengths=lengths,token=ref ()}
    :V.packed_keys
  val old=V.materializer meter arena
  fun equal values get expected=Vector.foldri
    (fn(i,_,ok)=>ok andalso get i=expected i) true values
  val bytes=equal goals (V.packed_goal_text keys) (#goal old) andalso
    equal bindings (fn i=>V.packed_text keys(nd+i)) (#binding old) andalso
    equal documents (V.packed_text keys) (#document old)
  fun text i=if i<nd then #document old i else #binding old(i-nd)
  val ranks=V.canonical_ranks_by meter (Vector.length lengths)
    (V.packed_compare keys)
  val oracle=V.canonical_text_ranks meter (Vector.length lengths) text
  val ordering=ranks=oracle andalso Vector.foldri(fn(i,_,ok)=>ok andalso
    List.all(fn suffix=>V.packed_compare_text keys(i,text i^suffix)=
      String.compare(text i,text i^suffix)) ["","x","\000\255"] andalso
    Vector.foldri(fn(j,_,good)=>good andalso
      V.packed_compare keys(i,j)=String.compare(text i,text j)) true lengths)
    true lengths
  fun index(true,i)=i | index(false,i)=nd+i
  fun validate(true,i)= #validate_document view i
    | validate(false,i)= #validate_binding view i
  val logical=V.logical_size_by meter arena
    (V.packed_length keys o index)
    (fn(k,s)=>V.packed_compare_text keys(index k,s)) validate
  val expected=V.logical_size meter arena old
  val old_scratch= !scratch
  val _= #close view ()
  val _= #close old ()
  (* Published bytes work after both original materializers close. *)
  val pure=Vector.foldri(fn(i,_,ok)=>ok andalso
    size(V.packed_text keys i)=Vector.sub(lengths,i)) true lengths
  val accounting=initial>=0 andalso old_scratch>= !scratch
  val _= #close builder ()
in bytes andalso ordering andalso logical=expected andalso pure andalso
  accounting end
fun test_compact_materializer wire = let
  val meter = V.new_meter ()
  val arena as {goals,bindings,documents,...} = V.parse meter
    {owner=wire,start=0,len=size wire}
  val view = V.materializer meter arena
  fun check i = let
    val expected = #goal_size view i
    val nodes = #nodes view true i
    val _ = #release_nodes view nodes
    val text = #goal view i
    val nodes = #nodes view true i
    val _ = #release_nodes view nodes
  in size text>0 andalso expected=size text andalso #goal view i=text
    andalso #goal_size view i=expected end
  val normal = Vector.foldri (fn (i,_,ok) => check i andalso ok) true goals
  (* Validation sentinels prove only that traversal ran. Rendering must
     replace them with complete canonical strings, including nested keys. *)
  val validated = V.materializer meter arena
  val _ = Vector.appi (fn(i,_)=> #validate_goal validated i) goals
  val _ = Vector.appi (fn(i,_)=> #validate_binding validated i) bindings
  val _ = Vector.appi (fn(i,_)=> #validate_document validated i) documents
  fun equal values get expected = Vector.foldri
    (fn(i,_,ok)=>ok andalso get i=expected i) true values
  val rendered = equal goals (#goal validated) (#goal view) andalso
    equal bindings (#binding validated) (#binding view) andalso
    equal documents (#document validated) (#document view)
  val V.Meter {scratch,...} = meter
  val before_close = !scratch
  val old_probe = !test_identity_probe
  val queued = ref false
  val _ = test_identity_probe := (fn event=>
    if event="materializer-cleared" andalso not(!queued) then
      (queued:=true;Thread.interrupt(Thread.self())) else ())
  val stopped = Exn.capture (fn()=>
    Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
      (fn _=> #close validated ())) ()
  val _ = test_identity_probe := old_probe
  val refunded = before_close- #storage_fee validated= !scratch
  val _ = #close validated ()
  val once = before_close- #storage_fee validated= !scratch
  val interrupted_close = case stopped of Exn.Exn Interrupt=>true
    | Exn.Exn error=>Exn.reraise error | Exn.Res _=>false
  val fresh_view = V.materializer meter arena
  val _ = V.test_exact_index_step_remaining := 1
  val failure = Exn.capture (#goal_size fresh_view) 0
  val _ = V.test_exact_index_step_remaining := 0
  val interrupted = case failure of Exn.Exn Interrupt => true | _ => false
in normal andalso rendered andalso Vector.length goals>0 andalso interrupted
  andalso !queued andalso interrupted_close andalso refunded andalso once
  andalso #goal_size fresh_view 0=size (#goal fresh_view 0) end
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
     descriptors=table descriptors,types=table types,
     terms={length=V.table_length terms,sub=fn i=>V.table_sub(terms,i)},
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


structure AtomHashFixture = struct
structure V = Codec.V2Syntax
fun scratch (V.Meter {scratch,...}) = !scratch
fun atoms () = Vector.fromList ["",String.implode (map Char.chr
  (if hash_modulo=1002487 then [14,129,194]
   else [2,103,239,128,99,20,144])),"ordinary"]
fun calls () = !test_feature_hash_calls
fun hits () = let
  val values=atoms ()
  val meter=V.new_meter ()
  val memo=Codec.new_atom_hash_memo meter values
  val _ = test_feature_hash_calls := 0
  val expected=Vector.map hash_string values
  val first=Vector.tabulate(3,#hash memo)
  val second=Vector.tabulate(3,#hash memo)
  val count=calls ()
  val retained=scratch meter
  val _ = #close memo ()
in first=expected andalso second=expected andalso count=3 andalso
  Vector.sub(values,0)<>Vector.sub(values,1) andalso
  Vector.sub(expected,0)=Vector.sub(expected,1) andalso
  retained=16*3+64+96 andalso scratch meter=96 end
fun capacity () = let
  fun run free expected_calls retained = let
    val meter=V.new_meter ()
    val base=V.scratch_limit-free
    val _ = V.reserve meter base
    val values=Vector.fromList ["a","b"]
    val memo=Codec.new_atom_hash_memo meter values
    val _ = test_feature_hash_calls := 0
    val one= #hash memo 0
    val two= #hash memo 0
    val count=calls ()
    val _ = #close memo ()
  in one=hash_string "a" andalso two=one andalso count=expected_calls
    andalso scratch meter=base+retained end
in run 0 2 0 andalso run 191 2 0 andalso run 192 1 96 end
fun eviction () = let
  val meter=V.new_meter ()
  val memo=Codec.new_atom_hash_memo meter (Vector.fromList ["evict"])
  val previous= !test_feature_hash_probe
  val forced=ref false
  val _ = test_feature_hash_calls := 0
  val _ = test_feature_hash_probe := (fn () => if !forced then () else let
    val _ = forced := true
    val amount=V.scratch_limit-scratch meter+1
    val _ = V.reserve meter amount
    val _ = V.release meter amount
  in if scratch meter=96 then () else raise Fail "atom memo not evicted"
  end)
  val result=Exn.capture (fn () => (#hash memo 0,#hash memo 0)) ()
  val _ = test_feature_hash_probe := previous
  val pair=Exn.release result
  val count=calls ()
  val _ = #close memo ()
in !forced andalso pair=(hash_string "evict",hash_string "evict")
  andalso count=2 andalso scratch meter=96 end
fun interrupted () = let
  val meter=V.new_meter ()
  val memo=Codec.new_atom_hash_memo meter (Vector.fromList ["retry"])
  val previous= !test_feature_hash_probe
  val _ = test_feature_hash_calls := 0
  val _ = test_feature_hash_probe := (fn () => raise Interrupt)
  val stopped=Exn.capture (#hash memo) 0
  val _ = test_feature_hash_probe := previous
  val first= #hash memo 0
  val second= #hash memo 0
  val count=calls ()
  val _ = #close memo ()
in (case stopped of Exn.Exn Interrupt => true | _ => false) andalso
  first=hash_string "retry" andalso second=first andalso count=2 andalso
  scratch meter=96 end
fun debits () = let
  val old_bytes= !Codec.byte_budget
  val old_comparisons= !Codec.comparison_budget
  val old_scan= !Codec.scan_budget
  val bytes=ref 123 and comparisons=ref 45
  val scan=Codec.new_scan 1024
  val _ = Codec.byte_budget := SOME bytes
  val _ = Codec.comparison_budget := SOME comparisons
  val _ = Codec.scan_budget := SOME scan
  val meter as V.Meter {work,...}=V.new_meter ()
  val Codec.Work {index,expansion,...}= !work
  val outcome=Exn.capture (fn () => let
    val memo=Codec.new_atom_hash_memo meter (atoms ())
    val first= #hash memo 0
    val second= #hash memo 0
    val _ = #close memo ()
  in first=second andalso !bytes=123 andalso !comparisons=45 andalso
    Codec.scan_used ()=0 andalso !index=0 andalso !expansion=0 end) ()
  val _ = Codec.byte_budget := old_bytes
  val _ = Codec.comparison_budget := old_comparisons
  val _ = Codec.scan_budget := old_scan
in Exn.release outcome end
end
fun test_atom_hash_hits () = AtomHashFixture.hits ()
fun test_atom_hash_capacity () = AtomHashFixture.capacity ()
fun test_atom_hash_eviction () = AtomHashFixture.eviction ()
fun test_atom_hash_interrupt () = AtomHashFixture.interrupted ()
fun test_atom_hash_debits () = AtomHashFixture.debits ()
fun test_atom_hash_mode disabled action = let
  val previous= !test_disable_atom_hash
  val _ = test_disable_atom_hash := disabled
  val _ = test_feature_hash_calls := 0
  val outcome=Exn.capture action ()
  val count= !test_feature_hash_calls
  val _ = test_disable_atom_hash := previous
in (Exn.release outcome,count) end
fun test_atom_hash_abort action = let
  val previous= !test_feature_hash_probe
  val _ = test_feature_hash_probe := (fn () => raise Interrupt)
  val stopped=Exn.capture action ()
  val _ = test_feature_hash_probe := previous
  val recovered=action ()
in ((case stopped of Exn.Exn Interrupt => true | _ => false),recovered) end

structure LengthFixture = struct
structure V = Codec.V2Syntax
fun vector xs = Vector.fromList xs
fun arena n : V.arena =
  {atoms=vector ["'a","thy","pair","triple","x","bool","C","\000\255"],
   descriptors=vector [],types=vector [V.Var 0,
     V.Oper(1,2,vector [0,0]),V.Oper(1,3,vector [1,0,1])],
   terms=V.owned_table(vector [V.Free(4,0),V.Bound(n,0),V.Const(5,6,1),
     V.Apply(0,2),V.Abs(2,3),V.Apply(4,1)]),
   goals=vector [{hypotheses=vector [0,3,0],conclusion=5},
     {hypotheses=vector [],conclusion=4}],bindings=vector [],
   documents=vector [],rows=vector []}
fun wide hypotheses : V.arena = let
  val repeated=Vector.tabulate(350000,fn _ => 0)
in {atoms=vector ["'a","thy","wide","x"],descriptors=vector [],
  types=if hypotheses then vector [V.Var 0] else
    vector [V.Var 0,V.Oper(1,2,repeated)],
  terms=V.owned_table(vector [V.Free(3,if hypotheses then 0 else 1)]),
  goals=vector [{hypotheses=if hypotheses then repeated else vector [],
    conclusion=0}],bindings=vector [],documents=vector [],rows=vector []} end
fun outcome (Exn.Res value) = "ok:" ^ value
  | outcome (Exn.Exn error) = General.exnMessage error
fun run_factory factory make limit budget stop evict mode =
  codec_guard 1000000 (fn () => let
    val before_context=Context.snapshot ()
    val before_serial=Context.mutation_serial ()
    val meter=V.new_meter ()
    val data=make meter
    val V.Meter {scratch,peak,work,output,...}=meter
    val _ = case budget of NONE => () | SOME n => let
      val Codec.Work {expansion,expansion_limit,...}= !work
    in work := Codec.Work {index=ref 0,expansion=expansion,
      index_limit=n,expansion_limit=expansion_limit} end
    val _ = V.test_length_output_limit := limit
    val view=factory meter data
    val _ = V.test_length_output_limit := NONE
    val optional=if evict then let
      val index=V.new_exact_index meter (fn (_:int) => 0w0) (op =)
        (fn i => i) (fn () => 2)
      val _ = #remember index 0
      val _ = #remember index 1
      val _ = V.reserve meter (V.scratch_limit- !scratch-2500)
    in SOME index end else NONE
    val events=ref ([] : (string * IntInf.int) list)
    val position=ref 0
    fun event value =
      (events := value:: !events; position := !position+1;
       if stop=SOME (!position) then raise Interrupt else ())
    fun action () = if mode=0 then
        Int.toString (#goal_size view 0)
      else if mode=2 then let
        fun one (i,_,rest) = let
          val expected= #goal_size view i
          val _= #validate_goal view i
          val text= #goal view i
          val cached= #goal view i
          val _= #validate_goal view i
        in (Int.toString expected ^ ":" ^ text ^ ":" ^ cached)::rest end
      in String.concat(Vector.foldri one [] (#goals data)) end
      else let
        val n= #goal_size view 0
        val cached= #goal_size view 0
        val text= #goal view 0
        val nodes= #nodes view true 0
        val _ = #release_nodes view nodes
        val other= #goal_size view 1
        val text_again= #goal view 0
      in Int.toString n ^ ":" ^ Int.toString cached ^ ":" ^ text ^ ":" ^
        String.concatWith "," (map Int.toString nodes) ^ ":" ^
        Int.toString other ^ ":" ^ text_again end
    fun metrics () = let val Codec.Work {index,expansion,...}= !work
      val indexed=case optional of NONE => ~1 | SOME index => #indexed index ()
    in (!scratch,!peak,!index,!expansion,!output,indexed) end
    val _ = V.test_length_event := event
    val result=Exn.capture action ()
    val first_trace=rev (!events)
    val first_metrics=metrics ()
    val _ = events := []
    val _ = V.test_length_event := (fn value => events := value:: !events)
    val retry=case result of Exn.Exn error =>
        if Exn.is_interrupt error then SOME (outcome(Exn.capture action ()))
        else NONE
      | _ => NONE
    val retry_trace=rev (!events)
    val final_metrics=metrics ()
    val _ = V.test_length_event := (fn _ => ())
    val unchanged=PolyML.pointerEq(before_context,Context.snapshot ()) andalso
      before_serial=Context.mutation_serial ()
  in (outcome result,first_trace,first_metrics,retry,retry_trace,
      final_metrics,unchanged) end) ()
fun run original data limit budget stop evict mixed =
  run_factory (if original then V.test_original_materializer
    else V.materializer) (fn _=>data) limit budget stop evict
      (if mixed then 1 else 0)
fun pair data limit budget stop evict mixed =
  run true data limit budget stop evict mixed=
  run false data limit budget stop evict mixed
fun equivalent () = let
  val extremes=case Int.maxInt of NONE => [] | SOME n => [n]
  val cases=map arena ([0,1,9,10,99,100,999,1000] @ extremes)
  fun check data = codec_guard 1000000 (fn () => let
    val old=V.test_original_materializer (V.new_meter ()) data
    val current=V.materializer (V.new_meter ()) data
    fun goal i = let
      val expected= #goal old i
      val length= #goal_size current i
    in length=size expected andalso #goal current i=expected end
  in goal 0 andalso goal 1 end) ()
in List.all check cases andalso
  List.all (fn data => pair data NONE NONE NONE false false) cases end
fun trace () = pair (arena 100) NONE NONE NONE false true andalso
  pair (arena 100) NONE NONE NONE true false andalso
  let val (_,_,(_,_,_,_,_,indexed),_,_,_,current)=
    run false (arena 100) NONE NONE NONE true false
  in indexed=0 andalso current end
fun limits () = let
  val data=arena 100
  val outputs=List.all (fn n => pair data (SOME n) NONE NONE false false)
    [0,1,16,32,64,128,256,1024]
  val work=List.all (fn n => pair data NONE (SOME n) NONE false false)
    [0,1,4,9,24,64]
  fun guarded data = pair data NONE NONE NONE false false andalso
    let val (result,_,_,_,_,_,_)=
      run false data NONE NONE NONE false false
    in String.isSubstring "v2 scratch" result end
in outputs andalso work andalso guarded(wide false) andalso
  guarded(wide true) end
fun interrupts () = let
  val data=arena 100
  val (_,trace,_,_,_,_,_)=run true data NONE NONE NONE false true
  val count=length trace
  val _ = if count>20 then () else raise Fail "empty length event ledger"
  fun check i = pair data NONE NONE (SOME i) false true andalso
    let val (first,_,_,retry,_,_,current)=
      run false data NONE NONE (SOME i) false true
    in String.isSubstring "Interrupt" first andalso
      (case retry of SOME value => String.isPrefix "ok:" value
        | NONE => false) andalso current end
in List.all check (List.tabulate(count,fn i => i+1)) end
fun planner_run prior make limit budget stop evict =
  run_factory (if prior then V.test_planned_materializer
    else V.materializer) make limit budget stop evict 2
fun planner_pair make limit budget stop evict =
  planner_run true make limit budget stop evict =
  planner_run false make limit budget stop evict
fun parsed wire meter = V.parse meter
  {owner=wire,start=0,len=size wire}
fun planner_trace wire = let
  val cases=map arena [0,1,9,10,99,100,999,1000]
  val owned=List.all(fn data=>planner_pair (fn _=>data)
    NONE NONE NONE false) cases
in owned andalso planner_pair (parsed wire) NONE NONE NONE false end
fun planner_limits () = let
  val make=fn _=>arena 100
  val outputs=List.all(fn n=>planner_pair make (SOME n) NONE NONE false)
    [0,1,16,32,64,128,256,1024]
  val work=List.all(fn n=>planner_pair make NONE (SOME n) NONE false)
    [0,1,4,9,24,64,128,256]
  val denied=List.all(fn data=>planner_pair (fn _=>data)
    NONE NONE NONE false) [wide false,wide true]
in outputs andalso work andalso denied andalso
  planner_pair make NONE NONE NONE true end
fun planner_interrupts wire = let
  val make=parsed wire
  val (_,events,_,_,_,_,_)=planner_run true make NONE NONE NONE false
  val kinds=Lib.mk_set(map #1 events)
  fun positions kind=let
    val all=List.mapPartial(fn(i,(name,_))=>if name=kind then SOME(i+1)
      else NONE) (ListPair.zip(List.tabulate(length events,I),events))
  in [hd all,List.nth(all,length all div 2),List.last all] end
  val cuts=Lib.mk_set(List.concat(map positions kinds))
  fun one at=planner_pair make NONE NONE (SOME at) false andalso
    let val (first,_,_,retry,_,_,current)=
      planner_run false make NONE NONE (SOME at) false
    in String.isSubstring "Interrupt" first andalso current andalso
      (case retry of SOME text=>String.isPrefix "ok:" text | NONE=>false)
    end
in length cuts>=10 andalso List.all one cuts end
(* Compare every observable field with the frozen current implementation,
   not a reimplementation of the new membership/formatting skeleton. *)
fun ecb_run make limit budget stop evict mode =
  run_factory V.test_ecb_materializer make limit budget stop evict mode
fun ecb_pair make limit budget stop evict mode =
  ecb_run make limit budget stop evict mode =
  run_factory V.materializer make limit budget stop evict mode
fun ecb_trace wire = let
  val extremes=case Int.maxInt of NONE=>[] | SOME n=>[n]
  val cases=map arena
    ([~1,0,1,9,10,99,100,999,1000,4095,4096,4097,9999,10000] @ extremes)
  fun one make=List.all(fn mode=>ecb_pair make NONE NONE NONE false mode)
    [0,2]
in List.all(fn data=>one(fn _=>data)) cases andalso one(parsed wire) end
fun ecb_limits () = let
  val make=fn _=>arena 4097
  fun one mode=List.all(fn n=>ecb_pair make (SOME n) NONE NONE false mode)
      [0,1,16,32,64,128,256,1024] andalso
    List.all(fn n=>ecb_pair make NONE (SOME n) NONE false mode)
      [0,1,4,9,24,64,128,256] andalso
    List.all(fn data=>ecb_pair(fn _=>data) NONE NONE NONE false mode)
      [wide false,wide true] andalso
    ecb_pair make NONE NONE NONE true mode
in List.all one [0,2] end
fun ecb_interrupts wire = let
  val make=parsed wire
  fun one mode=let
    val (_,events,_,_,_,_,_)=ecb_run make NONE NONE NONE false mode
    val kinds=Lib.mk_set(map #1 events)
    fun positions kind=let
      val all=List.mapPartial(fn(i,(name,_))=>if name=kind then SOME(i+1)
        else NONE) (ListPair.zip(List.tabulate(length events,I),events))
    in [hd all,List.nth(all,length all div 2),List.last all] end
    val cuts=Lib.mk_set(List.concat(map positions kinds))
    fun cut at=ecb_pair make NONE NONE (SOME at) false mode andalso
      let val (first,_,_,retry,_,_,current)=
        run_factory V.materializer make NONE NONE (SOME at) false mode
      in String.isSubstring "Interrupt" first andalso current andalso
        (case retry of SOME text=>String.isPrefix "ok:" text | NONE=>false)
      end
  in length cuts>=10 andalso List.all cut cuts end
in List.all one [0,2] end
fun planner_prefixes () = let
  fun data n = let
    val {descriptors,types,terms,goals,bindings,documents,rows,...}=arena 100
    val atom=String.implode(List.tabulate(n,fn i=>
      if i mod 7=0 then #"\000" else if i mod 11=0 then #"\255" else #"x"))
  in {atoms=vector[atom,"thy","pair","triple","x","bool","C",""],
      descriptors=descriptors,types=types,terms=terms,goals=goals,
      bindings=bindings,documents=documents,rows=rows}:V.arena end
in List.all(fn n=>planner_pair (fn _=>data n) NONE NONE NONE false)
  [0,1,9,10,99,100,248,254,255,256,257,999,8193] end

end
fun test_length_equivalence () = LengthFixture.equivalent ()
fun test_length_trace () = LengthFixture.trace ()
fun test_length_limits () = LengthFixture.limits ()
fun test_length_interrupts () = LengthFixture.interrupts ()


fun test_planner_trace wire = LengthFixture.planner_trace wire
fun test_planner_limits () = LengthFixture.planner_limits ()
fun test_planner_interrupts wire = LengthFixture.planner_interrupts wire
fun test_planner_prefixes () = LengthFixture.planner_prefixes ()
fun test_ecb_planner_trace wire = LengthFixture.ecb_trace wire
fun test_ecb_planner_limits () = LengthFixture.ecb_limits ()
fun test_ecb_planner_interrupts wire = LengthFixture.ecb_interrupts wire

structure RenderFixture = struct
structure V = Codec.V2Syntax
val long_atom=String.concat(List.tabulate(8193,fn _ => "x"))
fun arena n : V.arena = let
  val {atoms,descriptors,types,terms,goals,bindings,documents,rows}=
    LengthFixture.arena n
  val atoms=Vector.mapi (fn (i,text) =>
    if i=0 then "" else if i=1 then long_atom
    else if i=4 then "\000\255:9" else text) atoms
in {atoms=atoms,descriptors=descriptors,types=types,terms=terms,goals=goals,
  bindings=bindings,documents=documents,rows=rows} end
fun framing () = codec_guard 1000000 (fn () => let
  val previous= !V.test_render_copy_probe
  val copies=ref ([] : int list)
  fun check n = let
    val data=arena n
    val old=V.test_original_materializer (V.new_meter ()) data
    val current=V.materializer (V.new_meter ()) data
    val expected= #goal old 0
    val other= #goal old 1
    val _ = V.test_render_copy_probe := (fn (phase,text) =>
      if phase="after" then copies := size text:: !copies else ())
    val actual= #goal current 0
    val actual_other= #goal current 1
  in actual=expected andalso actual_other=other andalso
    #goal_size current 0=size actual andalso
    #goal_size current 1=size actual_other end
  val extremes=case Int.maxInt of SOME maximum => [maximum] | NONE => []
  val outcome=Exn.capture (fn () => List.all check
    ([0,9,10,99,100,999,1000] @ extremes)) ()
  val _ = V.test_render_copy_probe := previous
in Exn.release outcome andalso List.exists (fn n => n=8193) (!copies)
  andalso List.exists (fn n => n=0) (!copies) end) ()
fun bounds () = codec_guard 1000000 (fn () => let
  val data=arena 100
  val old=V.test_original_materializer (V.new_meter ()) data
  val expected= #goal old 0
  fun check capacity reason = let
    val current=V.materializer (V.new_meter ()) data
    val previous= !V.test_render_capacity
    val _ = V.test_render_capacity := SOME capacity
    val outcome=Exn.capture (#goal current) 0
    val _ = V.test_render_capacity := previous
    val rejected=case outcome of
        Exn.Exn (CodecFailure (Internal actual)) => actual=reason
      | Exn.Exn Interrupt => raise Interrupt | _ => false
  in rejected andalso #goal current 0=expected end
in check 1 "v2 goal write bounds" andalso
  check (size expected+1) "v2 goal total size" end) ()
fun interrupted () = codec_guard 1000000 (fn () => let
  val data=arena 100
  val old=V.test_original_materializer (V.new_meter ()) data
  val expected= #goal old 0
  val current=V.materializer (V.new_meter ()) data
  val previous= !V.test_render_copy_probe
  val copied=ref false
  val _ = V.test_render_copy_probe := (fn (phase,text) =>
    if phase="after" andalso size text=8193 then
      (copied := true; raise Interrupt) else ())
  val stopped=Exn.capture (#goal current) 0
  val _ = V.test_render_copy_probe := previous
  val recovered= #goal current 0
  val _ = V.test_render_copy_probe :=
    (fn _ => raise Fail "cached goal copied again")
  val cached=Exn.capture (#goal current) 0
  val _ = V.test_render_copy_probe := previous
in !copied andalso
  (case stopped of Exn.Exn Interrupt => true | _ => false) andalso
  recovered=expected andalso Exn.release cached=expected end) ()
end
fun test_render_framing () = RenderFixture.framing ()
fun test_render_bounds () = RenderFixture.bounds ()
fun test_render_interrupt () = RenderFixture.interrupted ()


(* Exercise the exact private seam, without exposing a production flag. *)
fun test_lookup_mode plain action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_lookup_plain
      val saved_reads = !test_lookup_reads
      val _ = test_lookup_plain := plain
      val _ = test_lookup_reads := 0
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val reads = !test_lookup_reads
      val _ = test_lookup_plain := previous
      val _ = test_lookup_reads := saved_reads
    in (Exn.release result,reads) end)
fun test_lookup_add cached request prior =
  add_with_document_lookup
    (if cached then cached_document_lookup else document_lookup)
    register_premises update_counts
    (fn old => update_document_with_old
      (fn change => fn fs => fn df => foldl
        (fn (f,t) => adjust change f t) df fs) (old ()))
    (fn context => fn obs as Observation {premises,...} => let
      val reason = status context obs
    in (reason,if Option.isSome reason then []
       else effective context premises) end) request prior
fun test_lookup_limits payload documents action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val old_payload = !test_payload_limit
      val old_documents = !test_document_limit
      val _ = test_payload_limit := payload
      val _ = test_document_limit := documents
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_payload_limit := old_payload
      val _ = test_document_limit := old_documents
    in Exn.release result end)
fun test_lookup_set_probe probe = test_lookup_probe := probe
fun test_lookup_order observation prior = let
  val events = ref []
  fun event value = events := value:: !events
  val old_probe = !test_lookup_probe
  val _ = test_lookup_probe := (fn () => event "lookup")
  fun register premises ids = let
    val result = register_premises premises ids
    val _ = event "register"
  in result end
  fun classify context (obs as Observation {premises,...}) = let
    val _ = event "classify"
    val reason = status context obs
  in (reason,if Option.isSome reason then []
     else effective context premises) end
  val result = Exn.capture (fn () => add_with_document_lookup
    cached_document_lookup register update_counts
    (fn old => update_document_with_old
      (fn change => fn fs => fn df => foldl
        (fn (f,t) => adjust change f t) df fs) (old ())) classify
    {epoch=epoch prior,observation=observation} prior) ()
  val _ = test_lookup_probe := old_probe
  val _ = Exn.release result
in rev (!events)=["register","lookup","classify"] end
fun test_lookup_failures () = let
  val fail = ref false
  val stop = ref false
  val comparisons = ref 0
  fun compare pair =
    (comparisons := !comparisons+1;
     if !stop then (stop := false; raise Interrupt) else ();
     if !fail then (fail := false; raise Fail "lookup compare") else ();
     String.compare pair)
  val document = {key="a",compatibility="c",schema="s",
    subject_fact=NONE,features=[1]}
  val documents = dadd "a" {document=document,active=0} (dempty compare)
  val cached = cached_document_lookup (documents,"a")
  val _ = comparisons := 0
  val _ = fail := true
  val first = not (#member cached ()) andalso !comparisons=1
  val retry = case #entry cached () of SOME d => #active d=0 | _ => false
  val hit = #member cached () andalso Option.isSome (#entry cached ())
    andalso !comparisons=2
  val missing = cached_document_lookup (documents,"b")
  val _ = comparisons := 0
  val miss = not (#member missing ()) andalso
    not (Option.isSome (#entry missing ())) andalso !comparisons=1
  val interrupted = cached_document_lookup (documents,"a")
  val _ = stop := true
  val irq = ((#member interrupted (); false) handle Interrupt => true)
  val recover = #member interrupted ()
  val original = document_lookup (documents,"a")
  val _ = fail := true
  val ordinary = not (#member original ()) andalso
    Option.isSome (#entry original ())
  val failed_entry = cached_document_lookup (documents,"a")
  val _ = fail := true
  val propagated = ((#entry failed_entry (); false)
    handle Fail "lookup compare" => true | _ => false)
  val entry_retry = Option.isSome (#entry failed_entry ())
in first andalso retry andalso hit andalso miss andalso irq andalso
   recover andalso ordinary andalso propagated andalso entry_retry end


fun test_world_guard ctx other mode = let
  fun altered environment generation = let
    val Context {namespace,namespace_generation,compatibility,schema,
      names,identities,background_oracles,...}=ctx
  in Context {environment=environment,generation=generation,
    namespace=namespace,namespace_generation=namespace_generation,
    compatibility=compatibility,schema=schema,names=names,
    identities=identities,background_oracles=background_oracles} end
  fun capture live namespace = V2World.capture {context=ctx,
    environment=Context.snapshot (),generation=Context.mutation_serial (),
    namespace=namespace,live=live}
  fun fresh live = valOf(capture live
    (hhAuthority.capture_namespace_fence ()))
  fun denied action = ((action (); false) handle
    CodecFailure (Unauthorized _) => true | _ => false)
  val world = fresh false
  fun check () = V2World.check world
in case mode of
    0 => let
      val owned=Codec.validation_context (Codec.SharedWorld world)
      val Context {compatibility=expected,...}=ctx
      val Context {compatibility=actual,...}=owned
      val Context {compatibility=foreign,...}=other
      val _=hhAuthority.fixture_reset_checks ()
    in check (); actual=expected andalso actual<>foreign andalso
       hhAuthority.fixture_checks ()=1 end
  | 1 => let val prior=Context.snapshot ()
         in Context.restore prior; denied check end
  | 2 => let
      val _=hhAuthority.fixture_dirty true
      val result=denied check
      val _=hhAuthority.fixture_dirty false
    in result end
  | 3 => let
      val (_,value)=hd(#allVal PolyML.globalNameSpace ())
      val _=hhAuthority.fixture_enter ("world_fence_write",value)
    in denied check end
  | 4 => let
      val _=hhAuthority.fixture_begin ()
      val pending=hhAuthority.capture_namespace_fence ()
      val rejected=denied(fn () => ignore(capture false pending))
      val old_rejected=denied check
      val _=hhAuthority.fixture_commit ()
      val committed=valOf(capture false pending)
      val _=V2World.check committed
      val _=check ()
    in rejected andalso old_rejected end
  | 5 => let
      val _=Context.restore(Context.snapshot ())
      val ordinary=Option.isSome(capture false
        (hhAuthority.capture_namespace_fence ()))
      val authority=denied(fn () => ignore(capture true
        (hhAuthority.capture_namespace_fence ())))
    in ordinary andalso authority end
  | 6 => let
      val _=hhAuthority.fixture_available false
      val absent=capture false (hhAuthority.capture_namespace_fence ())
      val _=hhAuthority.fixture_available true
    in not(Option.isSome absent) andalso Option.isSome(capture false
       (hhAuthority.capture_namespace_fence ())) end
  | 7 => let
      val _=hhAuthority.fixture_check_probe (fn () => raise Interrupt)
      val result=((check (); false) handle Interrupt => true | _ => false)
      val _=hhAuthority.fixture_check_probe (fn () => ())
    in result end
  | 8 => let
      val original=Context.snapshot ()
      val _=Theory.new_constant ("world_invariant_private",
        type_of(concl(DB.fetch "bool" "TRUTH")))
      val foreign=Context.snapshot ()
      val _=Context.restore original
      val wrong=altered foreign (Context.mutation_serial ())
      val valid=valOf(V2World.capture {
        context=altered (Context.snapshot ()) (Context.mutation_serial ()),
        environment=Context.snapshot (),generation=Context.mutation_serial (),
        namespace=hhAuthority.capture_namespace_fence (),live=true})
      val _=V2World.check valid
      val _=hhAuthority.fixture_reset_checks ()
      val absent=V2World.capture {context=wrong,environment=Context.snapshot (),
        generation=Context.mutation_serial (),namespace=NONE,live=true}
      val result=Exn.capture (fn()=>V2World.capture {context=wrong,
        environment=Context.snapshot (),generation=Context.mutation_serial (),
        namespace=hhAuthority.capture_namespace_fence (),live=false}) ()
    in not(Option.isSome absent) andalso hhAuthority.fixture_checks ()=0
      andalso (case result of
        Exn.Exn(CodecFailure(Unauthorized "stale v2 capture"))=>true
      | _=>false) end
  | 9 => let
      val environment=Context.snapshot ()
      val generation=Context.mutation_serial ()
      val wrong=altered environment (generation+1)
      fun make live=V2World.capture {context=wrong,environment=environment,
        generation=generation,namespace=hhAuthority.capture_namespace_fence (),
        live=live}
      val ordinary=valOf(make false)
      val _=V2World.check ordinary
      val exact=PolyML.pointerEq(V2World.context ordinary,wrong)
      val result=Exn.capture make true
    in exact andalso (case result of
        Exn.Exn(CodecFailure(Unauthorized "stale v2 capture"))=>true
      | _=>false) end
  | 10 => let
      val snapshot=Context.snapshot ()
      val serial=Context.mutation_serial ()
      val _=hhAuthority.fixture_reset_checks ()
      val _=hhAuthority.fixture_check_probe (fn()=>Context.restore snapshot)
      val result=Exn.capture check ()
      val _=hhAuthority.fixture_check_probe (fn()=>())
    in Context.snapshot_key snapshot=
         Context.snapshot_key(Context.snapshot ()) andalso
       Context.mutation_serial ()>serial andalso
       hhAuthority.fixture_checks ()=1 andalso
       (case result of
         Exn.Exn(CodecFailure(Unauthorized "stale v2 capture"))=>true
       | _=>false) end
  | _ => false
end

fun test_world_certificates ctx wire = codec_guard Codec.limit (fn () => let
  fun prepare () = let
    val meter=Codec.V2Syntax.new_meter ()
    val arena=Codec.V2Syntax.parse meter {owner=wire,start=0,len=size wire}
  in Codec.V2Syntax.prepare meter arena end
  val world=valOf(V2World.capture {context=ctx,
    environment=Context.snapshot (),generation=Context.mutation_serial (),
    namespace=hhAuthority.capture_namespace_fence (),live=false})
  val generic_prepared=prepare ()
  val callbacks=ref 0
  fun callback () = (callbacks:= !callbacks+1; V2World.check world)
  val _=hhAuthority.fixture_reset_checks ()
  val generic=Codec.new_v2_certificates callback ctx generic_prepared
  val generic_checks=hhAuthority.fixture_checks ()
  val callback_count= !callbacks
  val _= #close generic ()
  val shared_prepared=prepare ()
  val _=hhAuthority.fixture_reset_checks ()
  val shared=Codec.new_v2_certificates_source
    (Codec.SharedWorld world) shared_prepared
  val shared_checks=hhAuthority.fixture_checks ()
  val _= #close shared ()
  val _=hhAuthority.fixture_available false
  val absent=V2World.capture {context=ctx,
    environment=Context.snapshot (),generation=Context.mutation_serial (),
    namespace=hhAuthority.capture_namespace_fence (),live=false}
  val _=hhAuthority.fixture_available true
  val fallback=Codec.new_v2_certificates (fn () => ()) ctx (prepare ())
  val _= #test_activate fallback 0
  val later_capture=not(Option.isSome absent) andalso
    #test_cached fallback 0
  val _= #close fallback ()
  val weak_prepared=prepare ()
  val weak=Codec.new_v2_certificates (fn () => ()) ctx weak_prepared
  val _=Context.restore(Context.snapshot ())
  val weak_reject=((#current weak (); false) handle
    CodecFailure (Unauthorized _) => true | _ => false)
  val _= #close weak ()
  val stopped=Exn.capture (fn () => Codec.new_v2_certificates
    (fn () => raise Interrupt) ctx (prepare ())) ()
  val interrupted=case stopped of Exn.Exn Interrupt => true | _ => false
in generic_checks=3*shared_checks andalso shared_checks>0 andalso
   callback_count=2*shared_checks andalso later_capture andalso
   weak_reject andalso interrupted
end) ()

structure SymbolAdmissionFixture = struct
structure V = Codec.V2Syntax
fun scratch (V.Meter {scratch,...}) = !scratch
fun costs (V.Meter {work,...}) = let
  val Codec.Work {index,expansion,...}= !work
in (!index,!expansion) end
fun with_scope ctx wire action = codec_guard Codec.limit (fn () => let
  val meter=V.new_meter ()
  val arena=V.parse meter {owner=wire,start=0,len=size wire}
  val prepared=V.prepare meter arena
  fun current () = if current_context ctx then () else
    raise CodecFailure (Unauthorized "symbol fixture context changed")
  val proof=Codec.new_v2_certificates current ctx prepared
  val outcome=Exn.capture (fn () => action(meter,proof)) ()
  val _ = #close proof ()
in Exn.release outcome end) ()
fun capacity ctx wire = let
  fun run free ordinary = with_scope ctx wire (fn (meter,proof) => let
    val base= #test_charge proof ()
    val expected=8* #test_count proof+64
    val _ = if base=expected andalso #test_count proof=2 then ()
      else raise Fail "symbol capacity control"
    val _ = V.reserve meter (V.scratch_limit-scratch meter-free)
    val _ = test_symbol_activations := 0
    val activate=if ordinary then #test_uncached proof
      else #test_activate proof
    val _ = activate 0
    val first= #test_charge proof ()
    val _ = activate 0
    val count= !test_symbol_activations
    val state=(#test_cached proof 0,#test_cached proof 1)
    val debit=costs meter
  in (base,first,count,state,debit) end)
  val missed=run 63 false
  val ordinary=run 63 true
  val (base,charged,calls,state,_)=run 64 false
in missed=ordinary andalso
  (case missed of (n,m,2,(false,false),_) => n=m | _ => false) andalso
  charged=base+64 andalso calls=1 andalso state=(true,false) end
fun eviction ctx wire = with_scope ctx wire (fn (meter,proof) => let
  val base= #test_charge proof ()
  val initial_scratch=scratch meter
  val previous= !test_symbol_probe
  val forced=ref false
  val _ = test_symbol_probe := (fn phase => if phase<>"fee" then () else let
    val amount=V.scratch_limit-scratch meter+1
    val _ = V.reserve meter amount
    val _ = V.release meter amount
    val _ = if #test_charge proof ()=0 andalso
      #test_generation proof ()=1 then ()
      else raise Fail "symbol fee eviction did not clear"
  in forced := true end)
  val outcome=Exn.capture (#test_activate proof) 0
  val _ = test_symbol_probe := previous
  val _ = Exn.release outcome
  val _ = #test_activate proof 0
in !forced andalso not (#test_cached proof 0) andalso
  #test_charge proof ()=0 andalso scratch meter=initial_scratch-base end)
fun rollback ctx wire = let
  fun run interrupt = with_scope ctx wire (fn (_,proof) => let
    val base= #test_charge proof ()
    val previous= !test_symbol_probe
    val _ = test_symbol_probe := (fn phase => if phase<>"fee" then () else
      if interrupt then raise Interrupt else raise Fail "symbol fee probe")
    val outcome=Exn.capture (#test_activate proof) 0
    val _ = test_symbol_probe := previous
    val expected=case outcome of Exn.Exn Interrupt => interrupt
      | Exn.Exn (Fail "symbol fee probe") => not interrupt | _ => false
    val clean= #test_charge proof ()=base andalso
      not (#test_cached proof 0) andalso #test_generation proof ()=0
    val _ = #test_activate proof 0
  in expected andalso clean andalso #test_cached proof 0 andalso
    #test_charge proof ()=base+64 end)
in run false andalso run true end
fun asynchronous ctx wire = with_scope ctx wire (fn (_,proof) => let
  val base= #test_charge proof ()
  val previous= !test_symbol_probe
  val requested=ref false
  val _ = test_symbol_activations := 0
  val _ = test_symbol_probe := (fn phase => if phase<>"fee" then () else
    (requested := true; Thread.interrupt (Thread.self ())))
  val outcome=Thread_Attributes.with_attributes
    Thread_Attributes.public_interrupts (fn _ =>
      Exn.capture (#test_activate proof) 0)
  val _ = test_symbol_probe := previous
  val published= #test_cached proof 0 andalso
    #test_charge proof ()=base+64
  val _ = #test_activate proof 0
in !requested andalso published andalso !test_symbol_activations=1 andalso
  (case outcome of Exn.Exn Interrupt => true | _ => false) end)
fun fence ctx wire = with_scope ctx wire (fn (_,proof) => let
  val base= #test_charge proof ()
  val previous= !test_symbol_probe
  val reached=ref false
  val _ = test_symbol_probe := (fn phase => if phase<>"built" then () else
    (reached := true; Context.restore (Context.snapshot ())))
  val outcome=Exn.capture (#test_activate proof) 0
  val _ = test_symbol_probe := previous
in !reached andalso not (#test_cached proof 0) andalso
  #test_charge proof ()=base andalso
  (case outcome of Exn.Exn (CodecFailure (Unauthorized _)) => true
    | Exn.Exn Interrupt => raise Interrupt | _ => false) end)
end
fun test_symbol_capacity ctx wire = SymbolAdmissionFixture.capacity ctx wire
fun test_symbol_eviction ctx wire = SymbolAdmissionFixture.eviction ctx wire
fun test_symbol_rollback ctx wire = SymbolAdmissionFixture.rollback ctx wire
fun test_symbol_async ctx wire = SymbolAdmissionFixture.asynchronous ctx wire
fun test_symbol_fence ctx wire = SymbolAdmissionFixture.fence ctx wire
fun test_symbol_mode disabled action = let
  val previous= !test_symbol_no_fill
  val _ = test_symbol_no_fill := disabled
  val _ = test_symbol_activations := 0
  val outcome=Exn.capture action ()
  val count= !test_symbol_activations
  val _ = test_symbol_no_fill := previous
in (Exn.release outcome,count) end


structure TypedRefsFixture = struct
open Codec
fun outcome (Exn.Res ()) = "ok"
  | outcome (Exn.Exn Interrupt) = "interrupt"
  | outcome (Exn.Exn (Fail why)) = "fail:" ^ why
  | outcome (Exn.Exn (CodecFailure (Resource why))) = "resource:" ^ why
  | outcome (Exn.Exn (CodecFailure (Internal why))) = "internal:" ^ why
  | outcome (Exn.Exn error) = "other:" ^ General.exnMessage error
fun run numeric kind budget stop = codec_guard 1000000 (fn () => let
  val before_context = Context.snapshot ()
  val serial = Context.mutation_serial ()
  val Work {index,expansion,...} = new_work 1000000
  val maximum = case budget of NONE => 4000000 | SOME n => n
  val fuel = Work {index=index,expansion=expansion,
    index_limit=8000000,expansion_limit=maximum}
  val owner = ref ()
  val expected = if kind=7 then NONE else SOME owner
  val graph = new_recipe_graph NONE (ref (dempty codec_string_compare))
    fuel [] true false (if kind=0 orelse kind=9 then 11 else 12)
    (fn _ => ()) (RetainCanonical expected)
  fun number n = if numeric then Index n else Text (Int.toString n)
  fun op_type a b = [Text "t",Text "min",Text "fun",number a,number b]
  val definitions =
    [[Text "v",Text "'a"],[Text "t",Text "min",Text "bool"],
     op_type 0 1,op_type 0 2,
     [Text "C",Text "min",Text "=",number 3],
     [Text "B",number 0,number 0],[Text "L",number 0,number 5],
     [Text "F",Text "x",number 0],[Text "A",number 6,number 7],
     [Text "A",number 4,number 8],[Text "A",number 9,number 7]]
  val events = ref ([] : (string * int) list)
  val position = ref 0
  val old_event = !test_refs_event
  val old_native = !test_native_probe
  fun event value =
    (events := value:: !events; position := !position+1;
     if stop=SOME (!position) then raise Interrupt else ())
  val _ = test_refs_event := event
  val _ = test_native_probe := (fn name => event ("native:" ^ name,0))
  fun define (i,parts) = ignore (#verified graph
    (CheckedDefinition(owner,i,parts)))
  fun action () = let
    val _ = foldl (fn (parts,i) => (define(i,parts); i+1)) 0 definitions
    val _ = if kind=1 then define (11,[Text "F",Text "bad",number 11])
      else if kind=2 then define (11,[Text "F",Text "bad",number 12])
      else if kind=3 then define (11,[Text "F",Text "bad",number 7])
      else if kind=4 then define (11,[Text "B",number (~1),number 1])
      else if kind=5 then define (11,[Text "A",number 10,number 7])
      else if kind=6 then ignore (#verified graph
        (CheckedDefinition(ref (),11,[Text "v",Text "'b"])))
      else if kind=8 then
        (define (11,[Text "B",number 0,number 1]);
         #scope graph ([],number 11))
      else if kind=9 then #ordered graph [number 10,number 10]
      else ()
    val _ = #scope graph ([],number 10)
    val _ = #ordered graph []
    val _ = #canonical graph ([],number 10)
    val _ = List.app (#activate graph) [0,1,2,3,4]
  in () end
  val result = Exn.capture action ()
  val _ = test_refs_event := old_event
  val _ = test_native_probe := old_native
  val bytes = case !byte_budget of NONE => ~1 | SOME n => !n
  val metrics = (!index,!expansion,scan_used (),bytes)
  val unchanged = PolyML.pointerEq(before_context,Context.snapshot ()) andalso
    serial=Context.mutation_serial ()
in (outcome result,rev (!events),metrics,unchanged) end) ()
fun pair kind budget stop =
  run false kind budget stop = run true kind budget stop
fun equivalent () = pair 0 NONE NONE andalso
  let val (result,events,_,fresh) = run true 0 NONE NONE
  in result="ok" andalso length events>20 andalso fresh end andalso
  List.all (fn n => pair 0 (SOME n) NONE) [0,1,4,15,31,63,100]
fun ownership_and_wire () = codec_guard 1000000 (fn () => let
  val owner = ref ()
  val graph = new_recipe_graph NONE (ref (dempty codec_string_compare))
    (new_work 1000000) [] false false 2 (fn _ => ())
    (RetainCanonical (SOME owner))
  val _ = #define graph (["v","'a"],17,0)
  val duplicate = outcome (Exn.capture (fn () =>
    ignore (#define graph (["v","'a"],17,1))) ())
  val _ = #verified graph
    (CheckedDefinition(owner,1,[Text "v",Text "'a"]))
  val bad_text = new_recipe_graph NONE
    (ref (dempty codec_string_compare)) (new_work 1000000)
    [] false false 2 (fn _ => ()) (RetainCanonical NONE)
  val _ = #define bad_text (["v","'a"],0,0)
  val malformed = outcome (Exn.capture (fn () =>
    ignore (#define bad_text (["F","x","00"],0,1))) ())
  val wire_graph = new_recipe_graph NONE
    (ref (dempty codec_string_compare)) (new_work 1000000)
    [] false false 1 (fn _ => ()) (RetainCanonical NONE)
  val _ = #define wire_graph (["t","min","bool"],23,0)
  val prior = case !byte_budget of SOME n => !n | NONE => ~1
  val _ = #canonical wire_graph ([],Text "0")
  val after = case !byte_budget of SOME n => !n | NONE => ~1
in duplicate="fail:duplicate recipe" andalso malformed="fail:integer"
   andalso after-prior=23 end) ()
fun errors () = let
  val expected = [(1,"fail:forward"),(2,"fail:node index"),
    (3,"fail:type sort"),(4,"fail:integer"),
    (5,"fail:application function"),
    (6,"internal:recipe certificate scope"),
    (7,"internal:unexpected recipe certificate"),
    (8,"fail:unbound or mistyped"),
    (9,"fail:noncanonical hypothesis order")]
  fun check (kind,message) = pair kind NONE NONE andalso
    let val (actual,_,_,fresh) = run true kind NONE NONE
    in actual=message andalso fresh end
in List.all check expected andalso ownership_and_wire () end
fun interrupts () = let
  val (good,events,_,_) = run false 0 NONE NONE
  val count = length events
  fun check position = pair 0 NONE (SOME position) andalso
    let val (result,_,_,fresh) = run true 0 NONE (SOME position)
    in result="interrupt" andalso fresh andalso pair 0 NONE NONE end
in good="ok" andalso count>20 andalso
   List.all check (List.tabulate(count,fn i => i+1)) end
fun prechecked_layout () = let
  fun run omitted maximum = codec_guard 1000000 (fn () => let
    val environment=Context.snapshot ()
    val serial=Context.mutation_serial ()
    val owner=ref ()
    val Work {index,expansion,...}=new_work 1000000
    val fuel=Work {index=index,expansion=expansion,
      index_limit=8000000,expansion_limit=maximum}
    val mode=if omitted then PrecheckedLayout owner
      else RetainCanonical (SOME owner)
    val graph=new_recipe_graph NONE (ref(dempty codec_string_compare))
      fuel [] false false 2 (fn _=>()) mode
    val events=ref ([]:(string * int) list)
    val previous= !test_refs_event
    val _=test_refs_event := (fn event=>events:=event:: !events)
    fun define scope i parts=ignore(#verified graph
      (CheckedDefinition(scope,i,parts)))
    val wrong=outcome(Exn.capture(fn()=>define (ref()) 0
      [Text "t",Text "min",Text "bool"])())
    val result=Exn.capture(fn()=>
      (define owner 0 [Text "t",Text "min",Text "bool"];
       define owner 1 [Text "F",Text "p",Index 0];
       #scope graph ([],Index 1); #ordered graph []))()
    fun metrics ()=(!index,!expansion,scan_used (),
      case !byte_budget of NONE=> ~1 | SOME used=> !used)
    val semantic=(outcome result,rev(!events),metrics(),wrong)
    val prior_metrics=metrics()
    val calls=length(!events)
    (* Invalid roots must not be inspected in the omitted mode. *)
    val canonical=outcome(Exn.capture(fn()=> #canonical graph
      ([],Index(if omitted then ~1 else 1)))())
    val untouched=not omitted orelse
      (prior_metrics=metrics() andalso calls=length(!events))
    val _=test_refs_event := previous
    val fresh=PolyML.pointerEq(environment,Context.snapshot()) andalso
      serial=Context.mutation_serial()
  in (semantic,canonical,untouched andalso fresh) end)()
  fun equal budget=let
    val (kept,_,fresh1)=run false budget
    val (omitted,_,fresh2)=run true budget
  in kept=omitted andalso fresh1 andalso fresh2 end
  val ((good,_,_,wrong),canonical,fresh)=run false 1000
  val (_,rejected,untouched)=run true 1000
in List.all equal [0,1,2,4,1000] andalso good="ok" andalso
  wrong="internal:recipe certificate scope" andalso canonical="ok" andalso
  rejected="internal:canonical replay of prechecked layout" andalso
  fresh andalso untouched end
end
fun test_refs_equivalence () = TypedRefsFixture.equivalent ()
fun test_prechecked_layout () = TypedRefsFixture.prechecked_layout ()
fun test_refs_errors () = TypedRefsFixture.errors ()
fun test_refs_interrupts () = TypedRefsFixture.interrupts ()
fun test_width_boundaries () = let
  val maximum = case Int.maxInt of SOME n => n | NONE => 1000000000
  fun powers n = n :: (if n<=maximum div 10 then powers(n*10) else [])
  fun around n = [n-1,n] @ (if n<maximum then [n+1] else [])
  val positive = List.concat (map around (powers 1))
  val values = 0 :: positive @ map (fn n => ~n) positive @
    (case Int.minInt of NONE => [] | SOME n => [n]) @
    (case Int.maxInt of NONE => [] | SOME n => [n])
in List.all (fn n => decimal_width n=size(Int.toString n)) values end
fun test_refs_mode text action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !Codec.test_refs_text
      val formats = !Codec.test_refs_formats
      val _ = Codec.test_refs_text := text
      val _ = Codec.test_refs_formats := 0
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val actual = !Codec.test_refs_formats
      val _ = Codec.test_refs_text := previous
      val _ = Codec.test_refs_formats := formats
    in (Exn.release result,actual) end)

structure NumericCounterFixture = struct
open Codec
structure V=V2Syntax
fun scratch (V.Meter {scratch,...}) = !scratch
fun peak (V.Meter {peak,...}) = !peak
fun width counter = case !counter of NumericBuckets {buckets,...} =>
  Array.length buckets | _ => 0
fun equal_counts values = let
  val expected=foldl (fn (f,table) => dadd f
    (1+(case Redblackmap.peek(table,f) of NONE => 0 | SOME n => n)) table)
    (dempty Int.compare) values
  val meter=V.new_meter ()
  val counter=new_numeric_counter ()
  val initial=scratch meter
  val _=List.app (increment_numeric_counter (SOME meter) counter) values
  val grown=width counter>0
  val result=ordered_numeric_counter counter
  val _=close_numeric_counter (SOME meter) counter
in grown andalso result=dlist expected andalso scratch meter=initial end
fun collisions () = let
  val colliding=List.tabulate(257,fn i => i*65537)
  val extremes=List.mapPartial (fn x => x) [Int.minInt,Int.maxInt]
  val values=colliding @ [~1,0,1] @ extremes
in List.all (fn f => counter_position 128 f=0) colliding andalso
  equal_counts (values @ rev values) end
fun capacity () = let
  val meter=V.new_meter ()
  val counter=new_numeric_counter ()
  val initial=scratch meter
  val blocked=V.scratch_limit-7000
  val _=V.reserve meter blocked
  val values=List.tabulate(128,fn i => i-64)
  val _=List.app (increment_numeric_counter (SOME meter) counter) values
  val stayed=width counter=2
  val charge=scratch meter-blocked-initial
  val _=V.release meter blocked
  val _=increment_numeric_counter (SOME meter) counter 128
  val latched=width counter=2 andalso scratch meter=charge
  val other=new_numeric_counter ()
  val _=List.app (increment_numeric_counter (SOME meter) other) values
  val grew=width other>2
  val _=close_numeric_counter (SOME meter) other
  val expected=map (fn f => (f,1)) (values @ [128])
  val result=ordered_numeric_counter counter
  val _=close_numeric_counter (SOME meter) counter
  val _=V.reserve meter V.scratch_limit
  val fallback=new_numeric_counter ()
  val _=List.app (increment_numeric_counter (SOME meter) fallback) values
  val no_array=width fallback=0 andalso
    ordered_numeric_counter fallback=map (fn f => (f,1)) values
  val _=close_numeric_counter (SOME meter) fallback
  val _=V.release meter V.scratch_limit
in stayed andalso latched andalso grew andalso result=expected andalso
  no_array andalso
  scratch meter=initial andalso peak meter<=V.scratch_limit end
fun interruption () = let
  fun run async = let
    val meter=V.new_meter ()
    val counter=new_numeric_counter ()
    val _=List.app (increment_numeric_counter (SOME meter) counter) [0,1,2]
    val previous= !test_counter_rebuild_probe
    val reached=ref false
    val _=test_counter_rebuild_probe := (fn () =>
      (reached := true; if async then Thread.interrupt(Thread.self ())
       else raise Interrupt))
    val outcome=Thread_Attributes.with_attributes
      Thread_Attributes.public_interrupts (fn _ =>
        Exn.capture (increment_numeric_counter (SOME meter) counter) 3)
    val _=test_counter_rebuild_probe := previous
    val clean=scratch meter=0 andalso width counter=0
    val _=increment_numeric_counter (SOME meter) counter 4
    val recovered=ordered_numeric_counter counter=
      map (fn f => (f,1)) [0,1,2,3,4]
    val _=close_numeric_counter (SOME meter) counter
  in !reached andalso clean andalso recovered andalso scratch meter=0
    andalso (case outcome of Exn.Exn Interrupt => true | _ => false) end
in run false andalso run true end
end
structure UniformCounterFixture = struct
open Codec
fun row fs = let val total=ref 0
  in (total,new_uniform_counter fs total) end
fun bump meter (total,cells) fs = let
  val old= !total
  val _=total:=old+1
in increment_count_features meter old cells fs end
fun trace action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old= !codec_restore_step
      val events=ref []
      val _=codec_restore_step:=(fn n=>events:=n:: !events)
      val result=Exn.capture(fn()=>Thread_Attributes.with_attributes original
        (fn _=>action()))()
      val _=codec_restore_step:=old
    in (Exn.release result,rev(!events)) end)
fun sequence updates = let
  val first=case updates of []=>[] | fs::_=>fs
  val left=row first
  val right=(ref 0,new_numeric_counter())
  fun run target = trace(fn()=>map (fn fs=>
    (bump NONE target fs; ordered_numeric_counter (#2 target))) updates)
  val (actual,events)=run left
  val (expected,old_events)=run right
  val _=close_numeric_counter NONE (#2 left)
  val _=close_numeric_counter NONE (#2 right)
in actual=expected andalso events=old_events andalso
   List.all (fn n=>n=50) events andalso
   length events=foldl (fn(fs,n)=>length fs+n) 0 updates end
fun ownership () = let
  val fs=[1,3,8]
  val left=row fs
  val right=row fs
  val _=bump NONE left fs
  val _=bump NONE right fs
  val _=bump NONE left [3,9]
  val independent=ordered_numeric_counter (#2 right)=[(1,1),(3,1),(8,1)]
  val scalar=Exn.capture(increment_numeric_counter NONE (#2 right)) 1
  val rejected=case scalar of
    Exn.Exn(CodecFailure(Internal "uniform scalar increment"))=>true | _=>false
  val _=close_numeric_counter NONE (#2 left)
  val _=close_numeric_counter NONE (#2 right)
  val closed=Exn.capture(increment_numeric_counter NONE (#2 right)) 1
in independent andalso rejected andalso
  (case closed of Exn.Exn(CodecFailure(Internal "closed counter"))=>true
    | _=>false) end
fun faults () = let
  val updates=[[1,3,8],[1,3,8],[3,9],[],[1]]
  fun run uniform stop kind =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn original=>let
        val target=if uniform then row(hd updates)
          else (ref 0,new_numeric_counter())
        val old= !codec_restore_step
        val events=ref []
        val _=codec_restore_step:=(fn n=>(events:=n:: !events;
          if length(!events)=stop then
            if kind=0 then raise CodecFailure(Resource "restore work")
            else if kind=1 then raise Interrupt
            else Thread.interrupt(Thread.self())
          else ()))
        val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
          Thread_Attributes.public_interrupts
          (fn _=>List.app(bump NONE target) updates))()
        val _=codec_restore_step:=old
        val _=close_numeric_counter NONE (#2 target)
        val stopped=case result of
          Exn.Exn(CodecFailure(Resource "restore work"))=>kind=0
        | Exn.Exn Interrupt=>kind<>0 | _=>false
      in (stopped,rev(!events)) end)
  fun attempt stop kind = let
    val left=run true stop kind
    val right=run false stop kind
  in #1 left andalso #1 right andalso #2 left= #2 right end
in List.all (fn stop=>List.all(attempt stop) [0,1,2])
     (List.tabulate(9,fn i=>i+1)) andalso sequence updates end
structure V=V2Syntax
val initial_features=[1,3,5,7]
val uniform_updates=[initial_features,initial_features,initial_features]
val seeded_updates=uniform_updates @ [[],[9],[11,13,15,17]]
fun scratch (V.Meter {scratch,...}) = !scratch
fun charge cells = case !cells of NumericBuckets {charge,...}=>charge | _=>0
fun oracle updates = foldl (fn(fs,table)=>foldl (fn(f,t)=>dadd f
  (1+(case Redblackmap.peek(t,f) of NONE=>0 | SOME n=>n)) t) table fs)
  (dempty Int.compare) updates
fun closed cells = case !cells of NumericClosed=>true | _=>false
fun metered denied = let
  val meter=V.new_meter()
  val target as (_,cells)=row initial_features
  val blocked=if denied then V.scratch_limit else 0
  val _=V.reserve meter blocked
  val _=List.app (bump (SOME meter) target) uniform_updates
  val uniform=case !cells of NumericUniform _=>true | _=>false
  val _=bump (SOME meter) target []
  val seeded=case !cells of NumericTree table=>
    map (fn(f,n)=>(f,!n)) (dlist table)=dlist(oracle uniform_updates)
    | _=>false
  val _=bump (SOME meter) target [9]
  val first=if denied then (case !cells of NumericFixed _=>true | _=>false)
    else (case !cells of NumericBuckets {buckets,...}=>
      Array.length buckets=2 | _=>false)
  val first_charge=charge cells
  val _=bump (SOME meter) target [11,13,15,17]
  val grown=if denied then (case !cells of NumericFixed _=>true | _=>false)
    else (case !cells of NumericBuckets {buckets,...}=>
      Array.length buckets>2 | _=>false)
  val exact=ordered_numeric_counter cells=dlist(oracle seeded_updates)
  val accounted=scratch meter=blocked+charge cells andalso
    (if denied then charge cells=0 else charge cells>first_charge)
  val _=close_numeric_counter (SOME meter) cells
  val refunded=closed cells andalso scratch meter=blocked
  val _=V.release meter blocked
in uniform andalso seeded andalso first andalso grown andalso exact andalso
  accounted andalso refunded andalso scratch meter=0 end
fun metered_faults () = let
  fun attempt rebuilding kind =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn _=>let
        val meter=V.new_meter()
        val target as (_,cells)=row initial_features
        val _=List.app (bump (SOME meter) target)
          (uniform_updates @ [[],[9]])
        val owned=charge cells>0 andalso scratch meter=charge cells
        val initial_charge=scratch meter
        val old_work= !codec_restore_step
        val old_probe= !test_counter_rebuild_probe
        val fired=ref false
        fun stop ()=(fired:=true;
          if kind=0 then raise CodecFailure(Resource "restore work")
          else if kind=1 then raise Interrupt
          else Thread.interrupt(Thread.self()))
        val _=if rebuilding then test_counter_rebuild_probe:=stop
          else codec_restore_step:=(fn _=>stop())
        val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
          Thread_Attributes.public_interrupts (fn _=>
            bump (SOME meter) target [11]))()
        val _=codec_restore_step:=old_work
        val _=test_counter_rebuild_probe:=old_probe
        val stopped=case result of
          Exn.Exn(CodecFailure(Resource "restore work"))=>kind=0
        | Exn.Exn Interrupt=>kind<>0 | _=>false
        (* A rebuild abort retains its prior bucket authority; only the new
           semantic cell inserted before rebuilding is committed. *)
        val updates=uniform_updates @ [[],[9]] @
          (if rebuilding then [[11]] else [])
        val exact=ordered_numeric_counter cells=dlist(oracle updates)
        val balanced=scratch meter=initial_charge andalso
          charge cells=initial_charge
        val _=close_numeric_counter (SOME meter) cells
        val clean=closed cells andalso scratch meter=0
      in owned andalso !fired andalso stopped andalso exact andalso balanced
        andalso clean andalso metered false end)
in List.all (fn rebuilding=>List.all (attempt rebuilding) [0,1,2])
  [false,true] end
end
val test_uniform_metered=UniformCounterFixture.metered
val test_uniform_metered_faults=UniformCounterFixture.metered_faults
val test_uniform_sequence=UniformCounterFixture.sequence
val test_uniform_faults=UniformCounterFixture.faults
val test_uniform_ownership=UniformCounterFixture.ownership
fun test_uniform_mode enabled action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old=(!Codec.test_uniform_enabled,!Codec.test_uniform_created,
        !Codec.test_uniform_promoted)
      val _=Codec.test_uniform_enabled:=enabled
      val _=Codec.test_uniform_created:=0
      val _=Codec.test_uniform_promoted:=0
      val result=Exn.capture(fn()=>Thread_Attributes.with_attributes original
        (fn _=>action()))()
      val stats={created= !Codec.test_uniform_created,
        promoted= !Codec.test_uniform_promoted}
      val (enabled,created,promoted)=old
      val _=Codec.test_uniform_enabled:=enabled
      val _=Codec.test_uniform_created:=created
      val _=Codec.test_uniform_promoted:=promoted
    in (Exn.release result,stats) end)
fun test_counter_collisions ()=NumericCounterFixture.collisions ()
fun test_counter_capacity ()=NumericCounterFixture.capacity ()
fun test_counter_interrupt ()=NumericCounterFixture.interruption ()
fun test_counter_mode plain action = let
  val previous= !Codec.test_counter_tree
  val _=Codec.test_counter_tree := plain
  val _=Codec.test_counter_promotions := 0
  val _=Codec.test_counter_cleanup := []
  val outcome=Exn.capture action ()
  val promotions= !Codec.test_counter_promotions
  val cleanup= !Codec.test_counter_cleanup
  val _=Codec.test_counter_tree := previous
in (Exn.release outcome,promotions,
  not(null cleanup) andalso List.all (fn (a,b) => a=b) cleanup) end
fun test_counter_abort action = let
  fun run threshold interrupt = let
    val previous= !Codec.test_counter_rebuild_probe
    val reached=ref false
    val owned=ref false
    val _=Codec.test_counter_promotions := 0
    val _=Codec.test_counter_frequency_owned := false
    val _=Codec.test_counter_rebuild_probe := (fn () =>
      if !Codec.test_counter_promotions<threshold then () else
        (reached := true;
         owned := !Codec.test_counter_frequency_owned;
         if interrupt then raise Interrupt
         else raise Fail "counter rebuild probe"))
    val _=Codec.test_counter_cleanup := []
    val outcome=Exn.capture action ()
    val cleanup= !Codec.test_counter_cleanup
    val completed= !Codec.test_counter_promotions
    val _=Codec.test_counter_rebuild_probe := previous
    val expected=case outcome of Exn.Exn Interrupt => interrupt
      | Exn.Exn (CodecFailure (Malformed "counter rebuild probe")) =>
          not interrupt
      | _ => false
    val (recovered,_,closed)=test_counter_mode false action
  in (!reached andalso completed>=threshold andalso
      (if threshold=0 then not (!owned) else !owned) andalso
      expected andalso closed andalso not(null cleanup) andalso
      List.all (fn (a,b) => a=b) cleanup,recovered) end
  val (failed,first)=run 0 false
  val (interrupted,second)=run 0 true
  val (late_failed,third)=run 5 false
  val (late_interrupted,fourth)=run 5 true
in (failed andalso interrupted andalso late_failed andalso late_interrupted,
    first,second,third,fourth) end

fun test_workspace_mode keep action = let
  val previous= !Codec.test_workspace_keep
  val _=Codec.test_workspace_keep := keep
  val _=Codec.test_workspace_drops := []
  val outcome=Exn.capture action ()
  val drops=rev (!Codec.test_workspace_drops)
  val _=Codec.test_workspace_keep := previous
in (Exn.release outcome,drops) end


fun test_decimal_text n = decimal_text n
fun test_decimal_frame s = frame s
fun test_decimal_storage () =
  (Vector.length decimal_text_table,
   Vector.foldl (fn (s,n) => size s+n) 0 decimal_text_table,
   PolyML.objSize decimal_text_table)
fun test_decimal_set_probe probe = test_decimal_probe := probe
fun test_decimal_mode plain action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_decimal_plain
      val hits = !test_decimal_hits
      val formats = !test_decimal_formats
      val _ = test_decimal_plain := plain
      val _ = test_decimal_hits := 0
      val _ = test_decimal_formats := 0
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val actual = (!test_decimal_hits,!test_decimal_formats)
      val _ = test_decimal_plain := previous
      val _ = test_decimal_hits := hits
      val _ = test_decimal_formats := formats
    in (Exn.release result,actual) end)

structure RetainedFixture = struct
structure V = Codec.V2Syntax
fun scratch (V.Meter {scratch,...}) = !scratch
val texts = Vector.fromList ["a","alias","pure"]
val rows = Vector.fromList
  [Vector.fromList [0,1],Vector.fromList [1,2],Vector.fromList [0,2]]
val last_scopes = ref 0
fun mode plain action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !Codec.test_retained_plain
      val probe = !test_retained_probe
      val saved_closed = !Codec.test_retained_closed
      val row_probe = !Codec.test_retained_rows
      val begin_probe = !Codec.test_retained_begin
      val scopes = ref 0
      val calls = ref []
      val ids = ref (dempty Int.compare)
      val valid = ref true
      fun row (_,indices,expected) = let
        fun visit ([],i) = if i=Vector.length indices then ()
              else valid := false
          | visit (p::rest,i) = let
              val id = Vector.sub(indices,i)
              val _ = case Redblackmap.peek(!ids,id) of
                  NONE => ids := dadd id p (!ids)
                | SOME old => if old=p then () else valid := false
            in visit(rest,i+1) end
      in visit(expected,0) end
      val _ = Codec.test_retained_plain := plain
      val _ = test_retained_probe := (fn p =>
        (calls := p:: !calls; probe p))
      val _ = Codec.test_retained_closed := []
      val _ = Codec.test_retained_rows := row
      val _ = Codec.test_retained_begin := (fn () =>
        (scopes := !scopes+1; ids := dempty Int.compare))
      val outcome = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val actual = (rev (!calls),rev (!Codec.test_retained_closed),!valid)
      val _ = Codec.test_retained_plain := previous
      val _ = test_retained_probe := probe
      val _ = Codec.test_retained_closed := saved_closed
      val _ = Codec.test_retained_rows := row_probe
      val _ = Codec.test_retained_begin := begin_probe
      val _ = last_scopes := !scopes
    in (Exn.release outcome,#1 actual,#2 actual,#3 actual) end)
fun run plain room = let
  val meter = V.new_meter ()
  val held = V.scratch_limit-room
  val _ = V.reserve meter held
  val compares = ref 0
  fun compare (a,b) = (compares := !compares+1;
    String.compare(identity_text a,identity_text b))
  fun replay registration = let
    fun visit (i,(table,bytes)) = let
      val ps = Vector.foldr (fn (id,ps) => identity_from_text(Vector.sub(texts,id))::ps) []
        (Vector.sub(rows,i))
      val (table,extra) = registration i ps ps table
    in (table,bytes+extra) end
    val (table,bytes) = foldl visit (dempty compare,0) [0,1,2]
  in (map (fn(p,())=>(identity_text p,())) (dlist table),bytes) end
  val (value,calls,closed,valid) = mode plain (fn () =>
    Codec.with_retained_registration meter 3 (fn i => Vector.sub(rows,i))
      replay)
in (value,calls,closed,valid,!compares,scratch meter=held) end
fun equivalence () = let
  val (current,calls,closed,valid,compares,clean) = run false 10000
  val (old,old_calls,_,_,old_compares,old_clean) = run true 10000
in current=old andalso calls=["a","alias","pure"] andalso
   length old_calls=6 andalso compares<old_compares andalso
   closed=[(V.scratch_limit-10000,V.scratch_limit-10000)] andalso
   valid andalso clean andalso old_clean end
fun capacity () = let
  val (old,old_calls,_,_,_,_) = run true 10000
  fun fallback room = let
    val (value,calls,closed,valid,_,clean) = run false room
  in value=old andalso calls=old_calls andalso null closed andalso
     valid andalso clean end
  val (value,calls,closed,valid,_,clean) = run false 1048
in fallback 0 andalso fallback 1047 andalso value=old andalso
   length calls=3 andalso closed=[(V.scratch_limit-1048,
     V.scratch_limit-1048)] andalso valid andalso clean end
fun failure () = let
  fun attempt interrupt = let
    val meter = V.new_meter ()
    val old = !test_retained_probe
    val first = ref true
    val calls = ref 0
    val _ = test_retained_probe := (fn _ =>
      (calls := !calls+1;
       if !first then (first := false;
         if interrupt then raise Interrupt else raise Fail "retained probe")
       else ()))
    val ps = [identity_from_text "pure"]
    val prior = dempty identity_compare
    fun replay registration = let
      val register = registration 0 ps
      val failed = Exn.capture (fn () => register ps prior) ()
      val cause = case failed of Exn.Exn Interrupt => interrupt
        | Exn.Exn (Fail why) => not interrupt andalso why="retained probe"
        | _ => false
      val (next,bytes) = register ps prior
      val (again,extra) = register ps next
    in cause andalso map (identity_text o #1) (dlist next)=
      map (identity_text o #1) (dlist again) andalso
      bytes=size(frame "pure") andalso extra=0 andalso !calls=2 end
    val outcome = Exn.capture (fn () =>
      Codec.with_retained_registration meter 1
        (fn _ => Vector.fromList [0]) replay) ()
    val _ = test_retained_probe := old
    val recovered = #6 (run false 10000)
  in Exn.release outcome andalso scratch meter=0 andalso recovered end
  fun escaping interrupt = let
    val meter = V.new_meter ()
    val ps = [identity_from_text "pure"]
    fun ids _ = if interrupt then raise Interrupt
      else raise Fail "retained IDs"
    val result = Exn.capture (fn () =>
      Codec.with_retained_registration meter 1 ids
        (fn registration => registration 0 ps ps
          (dempty identity_compare))) ()
    val cause = case result of Exn.Exn Interrupt => interrupt
      | Exn.Exn (Fail why) => not interrupt andalso why="retained IDs"
      | _ => false
  in cause andalso scratch meter=0 andalso #6 (run false 10000) end
in attempt false andalso attempt true andalso
   escaping false andalso escaping true end
end
fun test_retained_equivalence () = RetainedFixture.equivalence ()
fun test_retained_capacity () = RetainedFixture.capacity ()
fun test_retained_failure () = RetainedFixture.failure ()
fun test_retained_mode plain action = RetainedFixture.mode plain action
fun test_retained_set_probe probe = test_retained_probe := probe
fun test_retained_scopes () = !RetainedFixture.last_scopes

(* Directly exercise the production helper and ordinary add reference. *)
val test_bulk_balanced = ref true
fun test_bulk_set_probe probe = Codec.test_bulk_probe := probe
fun test_bulk_balance () = !test_bulk_balanced
fun test_bulk_charge n = Codec.retained_bulk_bytes
  (List.tabulate(n,fn _ => ([],NONE):Codec.checked_row))
fun test_bulk_wire state = Codec.encode (fn _ => NONE) state
fun test_bulk_mode plain action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val saved = !Codec.test_bulk_plain
      val uses = !Codec.test_bulk_uses
      val _ = Codec.test_bulk_plain := plain
      val _ = Codec.test_bulk_uses := 0
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val actual = !Codec.test_bulk_uses
      val _ = Codec.test_bulk_plain := saved
      val _ = Codec.test_bulk_uses := uses
    in (Exn.release result,actual) end)
fun test_bulk_direct room plain ctx groups =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      fun key [] = raise Fail "empty bulk fixture group"
        | key (Observation {key,...}::_) = key
      val rows = map (fn (_,os) => (os,NONE):Codec.checked_row)
        (dlist (dnew observation_compare (map (fn os => (key os,os)) groups)))
      val meter as Codec.V2Syntax.Meter {scratch,...} =
        Codec.V2Syntax.new_meter ()
      val fill = Codec.V2Syntax.scratch_limit-room
      val _ = Codec.V2Syntax.reserve meter fill
      val prior_scratch = !scratch
      val trace = ref []
      val saved = !codec_restore_step
      val _ = codec_restore_step := (fn n => trace := n:: !trace)
      fun insert (obs,state) = let
        val changed = add {epoch=epoch state,observation=obs} state
      in case #outcome changed of Rejected _ =>
           raise CodecFailure (Resource "semantic state")
         | _ => #state changed end
      fun registration _ _ = register_premises
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ =>
          if plain then SOME (foldl insert (empty ctx)
            (List.concat (map #1 rows)))
          else Codec.retained_bulk meter ctx rows registration)) ()
      val _ = codec_restore_step := saved
      val _ = test_bulk_balanced := !scratch=prior_scratch
      val _ = Codec.V2Syntax.release meter fill
    in (Exn.release result,rev (!trace)) end)
fun test_bulk_limits {observations,documents,payload,incidences} action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val saved = (!test_observation_limit,!test_document_limit,
                   !test_payload_limit,!test_incidence_limit)
      val _ = test_observation_limit := observations
      val _ = test_document_limit := documents
      val _ = test_payload_limit := payload
      val _ = test_incidence_limit := incidences
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val (observations,documents,payload,incidences) = saved
      val _ = test_observation_limit := observations
      val _ = test_document_limit := documents
      val _ = test_payload_limit := payload
      val _ = test_incidence_limit := incidences
    in Exn.release result end)

fun test_typed_writer old limits goal =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val saved = (!test_typed_frame_enabled,!test_typed_frames)
      val _ = test_typed_frame_enabled := true
      val _ = test_typed_frames := []
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ =>
          (if old then test_original_captured_goal_text_budgeted_with
           else captured_goal_text_budgeted_with) limits goal)) ()
      val trace = rev (!test_typed_frames)
      val _ = test_typed_frame_enabled := #1 saved
      val _ = test_typed_frames := #2 saved
    in (Exn.release result,trace) end)
fun test_typed_keys () = let
  val _ = test_typed_keys_enabled := true
  val _ = test_typed_keys_result := NONE
  val result = Exn.capture (fn () => captured_goal_text
    ([],boolSyntax.T)) ()
  val _ = test_typed_keys_enabled := false
in ignore (Exn.release result); !test_typed_keys_result=SOME true end
fun test_typed_interrupts goal = let
  val limits = {visits=4194304,scan=1073741824:IntInf.int,
    output=134217728,scratch=268435456:IntInf.int,depth=4096}
  val expected = #1 (test_typed_writer true limits goal)
  fun attempt old failure =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn original => let
        val saved = !test_typed_step
        val count = ref 0
        val _ = test_typed_step := (fn () =>
          (count := !count+1; if !count=12 then
            if failure then raise Fail "typed writer probe"
            else raise Interrupt else ()))
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original (fn _ =>
            test_typed_writer old limits goal)) ()
        val _ = test_typed_step := saved
        val stopped = case result of
            Exn.Exn Interrupt => not failure
          | Exn.Exn (Fail text) => failure andalso text="typed writer probe"
          | _ => false
        val actual = #1 (test_typed_writer old limits goal)
      in !count>=12 andalso stopped andalso actual=expected end)
in List.all (fn old => attempt old false andalso attempt old true)
     [true,false] end

fun test_match_last () = !test_match_report
fun test_match_set_probe probe = test_match_probe := probe
fun test_match_set_limit limit = test_match_visit_limit := limit
fun test_match_set_corruption mode = test_match_corruption := mode
fun test_match_state (Context {names,...}) name =
  case Redblackmap.peek(names,name) of NONE => "missing" | SOME fact =>
    case !(#memo fact) of Available NONE => "available"
      | Available (SOME _) => "pending" | Demanded NONE => "demanded"
      | Demanded (SOME _) => "in-progress" | Adopted _ => "adopted"
fun test_match_memos (Context {names,...}) name =
  case Redblackmap.peek(names,name) of NONE => NONE | SOME fact =>
    SOME(force_identity fact,force_statement fact)
fun test_match_mode enabled room action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val saved = (!test_match_enabled,!test_match_room)
      val _ = test_match_enabled := enabled
      val _ = test_match_room := room
      val _ = test_match_reads := 0
      val _ = test_match_emits := 0
      val _ = test_match_adopted := 0
      val _ = test_match_attempts := 0
      val _ = test_match_steps := 0
      val _ = test_match_need := 0
      val _ = test_match_captured_steps := 0
      val _ = test_match_normalized_steps := 0
      val _ = test_match_balanced := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val stats = test_match_snapshot ()
      val _ = test_match_report := stats
      val _ = test_match_enabled := #1 saved
      val _ = test_match_room := #2 saved
    in (Exn.release result,stats) end)

(* Append inside the private staged hhLearnDelta structure only. *)
structure CRCVectorFixture = struct
open Codec.V2Syntax
fun hexadecimal word = StringCvt.padLeft #"0" 8
  (String.map Char.toLower (Word32.toString word))
fun oracle {owner,start,len} = Codec.checksum
  (String.substring(owner,start,len))
fun vectors () = let
  val empty = ""
  val digits = "123456789"
  val nul = String.str (Char.chr 0)
  val payload = String.implode (List.tabulate(131089,fn i =>
    Char.chr ((37*i+11) mod 256)))
  val prefix = "unused" ^ nul ^ "prefix:"
  val owner = prefix ^ payload ^ nul ^ "unused-suffix"
  fun direct value = {owner=value,start=0,len=size value}
  fun slice n = {owner=owner,start=size prefix,len=n}
  val cases = [direct empty,direct digits,direct nul,
    {owner="ignored" ^ nul ^ digits ^ nul,start=8,len=9},
    {owner="before" ^ nul ^ "after",start=6,len=1}] @
    List.concat (map (fn n =>
      [direct (String.substring(payload,0,n)),slice n])
      [65535,65536,65537,131089])
  val known = Codec.checksum empty="00000000" andalso
    Codec.checksum digits="cbf43926" andalso
    Codec.checksum nul="d202ef8d"
  (* Exercise the actual checksum caller as well as the independent oracle.
     Same-meter admission/fallback controls belong to the companion fixture. *)
  val caller = List.all (fn view => checksum_view (new_meter ()) view=
    oracle view) cases
  val backend = #get native_crc32_provider ()
  val native = case backend of NONE =>
      (print "CRC_PROVIDER\tstatus=unavailable\tportable-only\n"; true)
    | SOME backend => let
        val {path,version} = #identity backend
        val canonical = OS.Path.isAbsolute path andalso
          OS.FileSys.realPath path=path andalso version<>""
        val _ = print ("CRC_PROVIDER\tstatus=native\tpath=" ^ path ^
          "\tversion=" ^ version ^ "\n")
      in canonical andalso List.all (fn view =>
        hexadecimal (native_crc32_checksum backend view)=oracle view) cases
      end
in known andalso caller andalso native end
fun classifiers () = let
  val tricky = "/tmp/No such file or directory/libz.so.1"
  val prefix = "Loading <" ^ tricky ^ "> failed: "
  val symbol = "load_sym <crc32> : /lib/libz.so.1: "
  fun typed code = native_crc32_missing_path
    (OS.SysErr ("No such file or directory",code))
in typed (SOME Posix.Error.noent) andalso
   typed (SOME Posix.Error.notdir) andalso
   not (typed (SOME Posix.Error.nomem)) andalso
   not (typed (SOME Posix.Error.mfile)) andalso not (typed NONE) andalso
   not (native_crc32_missing_path (Fail "No such file or directory"))
   andalso not (native_crc32_missing_library tricky
     (prefix ^ "Cannot allocate memory")) andalso
   not (native_crc32_missing_library tricky
     (prefix ^ "Too many open files")) andalso
   native_crc32_missing_library tricky
     (prefix ^ "libz.so.1: No such file or directory") andalso
   native_crc32_missing_library tricky (prefix ^ "image not found") andalso
   native_crc32_missing_library tricky
     (prefix ^ "wrong ELF class: ELFCLASS32") andalso
   not (native_crc32_missing_library "/other"
     (prefix ^ "No such file or directory")) andalso
   not (native_crc32_missing_library tricky
     ("No such file or directory: " ^ prefix ^ "Cannot allocate memory"))
   andalso not (native_crc32_missing_symbol "crc32"
     (symbol ^ "Cannot allocate memory")) andalso
   native_crc32_missing_symbol "crc32"
     (symbol ^ "undefined symbol: crc32") andalso
   not (native_crc32_missing_symbol "crc32"
     (symbol ^ "undefined symbol: crc32_extra")) andalso
   not (native_crc32_missing_symbol "crc32"
     (symbol ^ "undefined symbol: other_crc32")) andalso
   not (native_crc32_missing_symbol "crc32"
     ("load_sym <crc32_extra> : undefined symbol: crc32")) andalso
   not (native_crc32_missing_symbol "other"
     (symbol ^ "undefined symbol: crc32")) andalso
   native_crc32_missing_symbol "crc32"
     "load_sym <crc32> : /usr/lib/libz.dylib: symbol not found" andalso
   not (native_crc32_missing_symbol "crc32"
     (symbol ^ "undefined symbol: crc32; Cannot allocate memory"))
end
end
fun test_crc_vectors () = CRCVectorFixture.vectors ()
fun test_crc_classifiers () = CRCVectorFixture.classifiers ()

structure CRCResourceFixture = struct
open Codec.V2Syntax
type stats = {allocs:int,frees:int,live:int,peak:int,calls:int,
              sml:int,denied:int,gets:int}
fun snapshot () : stats =
  {allocs= !crc_test_allocs,frees= !crc_test_frees,
   live= !crc_test_live,peak= !crc_test_peak,calls= !crc_test_calls,
   sml= !crc_test_sml,denied= !crc_test_denied,gets= !crc_test_gets}
val last = ref (snapshot ())
fun mode disabled action = Thread_Attributes.with_attributes
  Thread_Attributes.no_interrupts (fn original => let
    val old = !crc_test_disabled
    val _ = crc_test_disabled := disabled
    val _ = crc_test_allocs := 0
    val _ = crc_test_frees := 0
    val _ = crc_test_live := 0
    val _ = crc_test_peak := 0
    val _ = crc_test_calls := 0
    val _ = crc_test_sml := 0
    val _ = crc_test_denied := 0
    val _ = crc_test_gets := 0
    val outcome = Exn.capture (fn () =>
      Thread_Attributes.with_attributes original (fn _ => action ())) ()
    val stats = snapshot ()
    val _ = last := stats
    val _ = crc_test_disabled := old
  in (Exn.release outcome,stats) end)
fun available () = Option.isSome (#get native_crc32_provider ())
fun balanced ({allocs,frees,live,...}:stats) = allocs=frees andalso live=0
fun span text = {owner=text,start=0,len=size text}
fun text n = CharVector.tabulate(n,fn i => Char.chr((31*i+i div 17) mod 256))

fun real_reload () = Thread_Attributes.with_attributes
  Thread_Attributes.no_interrupts (fn original => let
    val old = !crc_test_paths
    fun identity (backend:native_crc32_backend) = #identity backend
    val saved_identity = Option.map identity (#get native_crc32_provider ())
    val outcome = Exn.capture (fn () =>
      Thread_Attributes.with_attributes original (fn _ => let
        val _ = crc_test_paths :=
          SOME ["/__hol_crc_missing_fixture__/libz.so.1"]
        val _ = Foreign.Memory.setVolatileRef(crc_test_default_session,0w0)
        val missing = not (Option.isSome (#get native_crc32_provider ()))
        val _ = crc_test_paths := old
        val _ = Foreign.Memory.setVolatileRef(crc_test_default_session,0w0)
        val restored_identity =
          Option.map identity (#get native_crc32_provider ())
      in missing andalso saved_identity=restored_identity end)) ()
    val _ = crc_test_paths := old
    val _ = Foreign.Memory.setVolatileRef(crc_test_default_session,0w0)
  in Exn.release outcome end)

fun lifecycle () = let
  val resolves = ref 0 and present = ref true
  val fake : native_crc32_backend =
    {identity={path="/fixture/not-opened",version="fixture"},
     update=fn _ => (0:LargeInt.int)}
  val provider = new_native_crc32_provider (fn () =>
    (resolves := !resolves+1; if !present then SOME fake else NONE))
  val token = valOf (!crc_test_session)
  val first = Option.isSome (#get provider ()) andalso !resolves=1
  val _ = present := false
  val cached = Option.isSome (#get provider ()) andalso !resolves=1
  (* Simulate the exact runtime-cleared volatile token, retaining ML cache. *)
  val _ = Foreign.Memory.setVolatileRef(token,0w0)
  val missing = not (Option.isSome (#get provider ())) andalso !resolves=2
  val _ = present := true
  val _ = Foreign.Memory.setVolatileRef(token,0w0)
  val restored = Option.isSome (#get provider ()) andalso !resolves=3
  val _ = #reset provider ()
  val reset = Option.isSome (#get provider ()) andalso !resolves=4
  fun fault asynchronous = let
    val fail = ref true
    val provider = new_native_crc32_provider (fn () =>
      if !fail then (if asynchronous then raise Interrupt
                     else raise Fail "crc resolver fault") else NONE)
    val result = Exn.capture (#get provider) ()
    val stopped = case result of Exn.Exn Interrupt => asynchronous
      | Exn.Exn (Fail "crc resolver fault") => not asynchronous | _ => false
    val _ = fail := false
  in stopped andalso not (Option.isSome (#get provider ())) end
in first andalso cached andalso missing andalso restored andalso reset
   andalso fault false andalso fault true andalso real_reload () end

fun room () = let
  val input = text 65536
  val expected = Codec.checksum input
  val fee = native_crc32_fee (size input)
  val has_native = available ()
  fun attempt available_room disabled expect_fast = let
    val meter as Meter {scratch,...} = new_meter ()
    val _ = reserve meter (scratch_limit-available_room)
    val initial = !scratch
    val result = Exn.capture (fn () => mode disabled
      (fn () => checksum_view meter (span input))) ()
    val stats = !last
  in if available_room<4096 then
       (case result of Exn.Exn (CodecFailure(Resource "v2 scratch")) =>
          !scratch=initial andalso #gets stats=0 andalso #allocs stats=0
        | _ => false)
     else case result of Exn.Res (actual,stats) =>
       actual=expected andalso !scratch=initial andalso balanced stats andalso
       (if expect_fast then #gets stats=1 andalso
          (if has_native andalso not disabled then
             #calls stats=1 andalso #sml stats=0
           else #calls stats=0 andalso #sml stats=1)
        else #gets stats=0 andalso #calls stats=0 andalso #sml stats=1)
     | _ => false
  end
in attempt 0 false false andalso attempt 4095 false false andalso
   attempt 4096 false false andalso attempt (4096+fee-1) false false andalso
   attempt (4096+fee) false true andalso
   attempt (4096+fee) true true end

fun faults () = if not (available ()) then
  (print "CRC32_LIFETIME portable-only: native unavailable\n"; true)
  else let
    val input = text 65537
    val expected = Codec.checksum input
    fun attempt (event,index) kind = let
      val meter as Meter {scratch,...} = new_meter ()
      val old = !crc_test_probe
      val fired = ref false
      val _ = crc_test_probe := (fn actual =>
        if actual=(event,index) andalso not (!fired) then
          (fired := true;
           case kind of 0 => raise Fail "crc scoped fault"
             | 1 => raise Interrupt
             | 2 => Thread.interrupt(Thread.self ())
             | _ => raise CodecFailure(Resource "crc scoped resource"))
        else ())
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
          (fn _ => mode false (fn () => checksum_view meter (span input)))) ()
      val stats = !last
      val _ = crc_test_probe := old
      val stopped = case result of
          Exn.Exn (Fail "crc scoped fault") => kind=0
        | Exn.Exn Interrupt => kind=1 orelse kind=2
        | Exn.Exn (CodecFailure(Resource "crc scoped resource")) => kind=3
        | _ => false
      val clean = !scratch=4096 andalso balanced stats andalso
        #allocs stats=1 andalso #peak stats=1 andalso
        (kind<>2 orelse #calls stats=1)
      val fresh as Meter {scratch=fresh_scratch,...} = new_meter ()
      val (again,retry) = mode false
        (fn () => checksum_view fresh (span input))
    in !fired andalso stopped andalso clean andalso again=expected andalso
       !fresh_scratch=0 andalso balanced retry andalso #allocs retry=2
    end
    val events = [("allocated",65536),("copy",32767),
                  ("call",65536),("called",65536)]
  in List.all (fn event => List.all (attempt event) [0,1,2,3]) events end
end

type crc_stats = CRCResourceFixture.stats
val test_crc_mode = CRCResourceFixture.mode
val test_crc_available = CRCResourceFixture.available
val test_crc_lifecycle = CRCResourceFixture.lifecycle
val test_crc_room = CRCResourceFixture.room
val test_crc_faults = CRCResourceFixture.faults

(* Active publication controls exist only in the isolated codec harness. *)
type active_builder_stats = {attempts:int,admitted:int,balanced:bool}
val test_active_last_result = ref
  ({attempts=0,admitted=0,balanced=true}:active_builder_stats)
fun test_active_last () = !test_active_last_result
fun test_active_set_probe probe = Codec.test_active_builder_probe := probe
fun test_active_charge n = Codec.active_bulk_bytes
  (List.tabulate(n,fn _ => ([],NONE):Codec.checked_row))
fun test_active_mode enabled action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = (!Codec.test_active_enabled,
        !Codec.test_active_attempts,!Codec.test_active_admitted,
        !Codec.test_active_balanced)
      val _ = Codec.test_active_enabled := enabled
      val _ = Codec.test_active_attempts := 0
      val _ = Codec.test_active_admitted := 0
      val _ = Codec.test_active_balanced := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val stats = {attempts= !Codec.test_active_attempts,
        admitted= !Codec.test_active_admitted,
        balanced= !Codec.test_active_balanced}
      val _ = test_active_last_result := stats
      val (enabled,attempts,admitted,balanced) = previous
      val _ = Codec.test_active_enabled := enabled
      val _ = Codec.test_active_attempts := attempts
      val _ = Codec.test_active_admitted := admitted
      val _ = Codec.test_active_balanced := balanced
    in (Exn.release result,stats) end)
val test_active_direct_trace = ref ([]:int list)
fun test_active_trace () = !test_active_direct_trace
fun test_active_direct room plain ctx groups =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      fun key [] = raise Fail "empty active fixture group"
        | key (Observation {key,...}::_) = key
      val groups = map #2 (dlist (dnew observation_compare
        (map (fn os => (key os,os)) groups)))
      fun row os = let
        val obs as Observation {premises,...} = hd os
        val projected = if Option.isSome(status ctx obs) then NONE else
          SOME (os,map (fn p => (0,p)) (effective ctx premises),
                   map (fn p => (0,p)) premises)
      in (os,projected):Codec.checked_row end
      (* Insert a genuine unprojected gap without changing selected order.
         Direct helper tests own this private checked-row premise; the
         separate public decode tests prove the frontend gate itself. *)
      fun gaps [] = []
        | gaps (r::rs) = r::([],NONE)::gaps rs
      val rows = gaps (map row groups)
      val selected = List.concat (List.mapPartial
        (fn (_,p) => Option.map #1 p) rows)
      val meter as Codec.V2Syntax.Meter {scratch,...} =
        Codec.V2Syntax.new_meter ()
      val fill = Codec.V2Syntax.scratch_limit-room
      val _ = Codec.V2Syntax.reserve meter fill
      val saved = !codec_restore_step
      val trace = ref []
      val _ = codec_restore_step := (fn n => trace := n:: !trace)
      fun insert (obs,state) = let
        val result = add {epoch=epoch state,observation=obs} state
      in case #outcome result of Rejected _ =>
          raise CodecFailure(Resource "semantic state")
        | _ => #state result end
      fun register _ _ actual ids = register_premises actual ids
      fun update _ _ amount ps fs counts = update_counts amount ps fs counts
      fun update_df amount fs df = foldl
        (fn (f,t) => adjust amount f t) df fs
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ =>
          if plain then SOME(foldl insert (empty ctx) selected)
          else Codec.active_bulk meter ctx rows register (fn _=>update)
            (fn _=>update_df) (fn _=>()))) ()
      val _ = codec_restore_step := saved
      val _ = test_active_direct_trace := rev (!trace)
      val clean = !scratch=fill
      val _ = Codec.test_active_balanced :=
        (!Codec.test_active_balanced andalso clean)
      val _ = Codec.V2Syntax.release meter fill
    in (Exn.release result,rev (!trace)) end)

(* Threshold1 owns completed DF buckets; threshold5 also owns frequency
   buckets. These are actual protected numeric swaps, not guessed visits. *)
fun test_active_counter_abort threshold kind action = let
  val previous= !Codec.test_counter_rebuild_probe
  val reached=ref false
  val owned=ref false
  val _=Codec.test_counter_promotions := 0
  val _=Codec.test_counter_frequency_owned := false
  val _=Codec.test_counter_cleanup := []
  val _=Codec.test_counter_rebuild_probe := (fn () =>
    if !Codec.test_counter_promotions<threshold then () else
      (reached := true;
       owned := !Codec.test_counter_frequency_owned;
       if kind=0 then raise Fail "active numeric fault"
       else if kind=1 then raise Interrupt
       else Thread.interrupt(Thread.self ())))
  val result=Exn.capture (fn () =>
    Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
      (fn _ => action ())) ()
  val completed= !Codec.test_counter_promotions
  val cleanup= !Codec.test_counter_cleanup
  val numeric_clean= !Codec.test_active_numeric_live=0
  val active=test_active_last ()
  val _=Codec.test_counter_rebuild_probe := previous
  val stopped=case result of Exn.Exn Interrupt => kind<>0
    | Exn.Exn(CodecFailure(Malformed "active numeric fault")) => kind=0
    | _ => false
  val (retry,promotions,closed)=test_counter_mode false action
  val retried=test_active_last ()
in (!reached andalso completed>=threshold andalso
    !owned=(threshold=5) andalso stopped andalso
    #admitted active=1 andalso #balanced active andalso numeric_clean andalso
    not(null cleanup) andalso List.all (fn (a,b) => a=b) cleanup andalso
    promotions>5 andalso closed andalso #admitted retried=1 andalso
    #balanced retried andalso !Codec.test_active_numeric_live=0,retry) end


type source_index_stats =
  {attempts:int,admitted:int,cleanups:(int * int) list}
val test_source_index_report = ref
  ({attempts=0,admitted=0,cleanups=[]}:source_index_stats)
fun test_source_index_last () = !test_source_index_report
fun test_source_index_values (Stored {owners,...}) =
  map (fn {part=Codec.Loaded {source_keys,...},...}:owner =>
    map (fn (target,source) =>
      (identity_key_text target,identity_key_text source))
      (dlist source_keys)) owners
fun test_source_index_probe probe = Codec.test_sources_probe := probe
fun test_source_index_mode enabled room action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = (!Codec.test_sources_enabled,!Codec.test_sources_room,
        !Codec.test_sources_attempts,!Codec.test_sources_admitted,
        !Codec.test_sources_cleanups)
      val _ = Codec.test_sources_enabled := enabled
      val _ = Codec.test_sources_room := room
      val _ = Codec.test_sources_attempts := 0
      val _ = Codec.test_sources_admitted := 0
      val _ = Codec.test_sources_cleanups := []
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val stats = {attempts= !Codec.test_sources_attempts,
        admitted= !Codec.test_sources_admitted,
        cleanups=rev(!Codec.test_sources_cleanups)}
      val _ = test_source_index_report := stats
      val (enabled,room,attempts,admitted,cleanups) = previous
      val _ = Codec.test_sources_enabled := enabled
      val _ = Codec.test_sources_room := room
      val _ = Codec.test_sources_attempts := attempts
      val _ = Codec.test_sources_admitted := admitted
      val _ = Codec.test_sources_cleanups := cleanups
    in (Exn.release result,stats) end)

type checked_identity_stats =
  {chosen:int,cleanups:(int * int * int) list}
fun test_packed_mode enabled action = let
  val old= !test_packed_enabled
  val _=test_packed_enabled:=enabled
  val result=Exn.capture action ()
  val _=test_packed_enabled:=old
in Exn.release result end
fun test_packed_controller () = let
  fun one room kind = let
    val meter as Codec.V2Syntax.Meter {scratch,...}=Codec.V2Syntax.new_meter()
    val initial=Codec.V2Syntax.scratch_limit-room
    val _=Codec.V2Syntax.reserve meter initial
    val entered=ref false
    val live=ref false
    val saved_probe= !test_identity_probe
    val _=if kind=4 then test_identity_probe:=(fn event=>
      if event="controller-refunded" then Thread.interrupt(Thread.self())
      else ()) else ()
    val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.private_interrupts (fn _=>
        Codec.V2Syntax.with_program_controller meter (fn()=>
          (entered:=true;live:=true;
           let val outcome=Exn.capture(fn()=>
             if kind=0 then () else if kind=1 orelse kind=4 then
               raise Fail "controller"
             else if kind=2 then raise Interrupt
             else Thread.interrupt(Thread.self()))()
               val _=live:=false
           in Exn.release outcome end))))()
    val _=test_identity_probe:=saved_probe
    val expected=if room<1024 then
        (case result of Exn.Exn(CodecFailure(Resource "v2 scratch"))=>true
          | _=>false) andalso not(!entered) andalso !scratch=initial
      else if kind=0 then
        (case result of Exn.Res _=>true | _=>false) andalso
          !scratch=initial+1024
      else (case result of Exn.Exn(Fail "controller")=>kind=1 orelse kind=4
          | Exn.Exn Interrupt=>kind>1 | _=>false) andalso !scratch=initial
  in print("controller diag room="^Int.toString room^
       " kind="^Int.toString kind^" entered="^Bool.toString(!entered)^
       " live="^Bool.toString(!live)^" initial="^Int.toString initial^
       " final="^Int.toString(!scratch)^" expected="^
       Bool.toString expected^" result="^
       (case result of Exn.Res _=>"returned"
         | Exn.Exn error=>General.exnMessage error)^"\n");
     expected andalso not(!live) end
in one 1023 0 andalso List.all(one 1024) [0,1,2,3,4] end
fun test_packed_workspace () = let
  val workspace=Codec.new_identity_workspace()
  val unsealed=case Exn.capture (#reserve workspace) 1 of
      Exn.Exn(CodecFailure(Internal "unsealed checked workspace"))=>true
    | _=>false
  val cap=Codec.V2Syntax.scratch_limit
  val _= #seal workspace (137,200)
  val exact= #reserve workspace (cap-137)
  val denied=not(#reserve workspace 1)
  val _= #release workspace (cap-137)
  val retry= #reserve workspace (cap-137)
  val _= #release workspace (cap-137)
in unsealed andalso exact andalso denied andalso retry end
fun test_checked_identity_last () = !test_identity_report
fun test_checked_identity_probe probe = test_identity_probe:=probe
val test_checked_identity_key = identity_from_text
fun test_checked_rank_debit action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old_bytes= !codec_compare_bytes
      val old_steps= !codec_compare_steps
      val bytes=ref 0 and steps=ref 0
      val _=codec_compare_bytes:=(fn n=>bytes:= !bytes+n)
      val _=codec_compare_steps:=(fn()=>steps:= !steps+1)
      val result=Exn.capture(fn()=>Thread_Attributes.with_attributes original
        (fn _=>action()))()
      val _=codec_compare_bytes:=old_bytes
      val _=codec_compare_steps:=old_steps
    in (Exn.release result,!steps,!bytes) end)
fun test_checked_rank_order values =
  codec_guard Codec.limit (fn()=>let
    val texts=Vector.fromList values
    val count=Vector.length texts
    val meter as Codec.V2Syntax.Meter {scratch,peak,...}=
      Codec.V2Syntax.new_meter()
    val fee=3*(32+8*count)
    val _=Codec.V2Syntax.reserve meter fee
    val ranks=Codec.V2Syntax.canonical_text_ranks meter count
      (fn i=>Vector.sub(texts,i))
    fun pair i j=Int.compare(Vector.sub(ranks,i),Vector.sub(ranks,j))=
      String.compare(Vector.sub(texts,i),Vector.sub(texts,j))
    val exact=Vector.foldri(fn(i,_,ok)=>ok andalso
      Vector.foldri(fn(j,_,good)=>good andalso pair i j) true texts)
      true texts
    val charged= !scratch=fee andalso !peak=fee
    val _=Codec.V2Syntax.release meter fee
  in exact andalso charged andalso !scratch=0 end) ()
fun test_checked_rank_guard cut action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old= !test_identity_rank_cut
      val _=test_identity_rank_cut:=cut
      val result=Exn.capture(fn()=>Thread_Attributes.with_attributes original
        (fn _=>action()))()
      val _=test_identity_rank_cut:=old
    in Exn.release result end)
fun test_checked_rank_budget action = test_checked_rank_guard 1 action
fun test_checked_identity_size_parity witness state =
  codec_guard Codec.limit (fn()=>let
    val wire=Codec.encode_v2 witness state
    val meter=Codec.V2Syntax.new_meter()
    val arena=Codec.V2Syntax.parse meter {owner=wire,start=0,len=size wire}
    val prepared=Codec.V2Syntax.prepare_with true meter arena
    val (selected,logical)=Codec.V2Syntax.with_prepared prepared
      (fn{compact,legacy_size,view,...}=>let
        val selected=Option.isSome compact
        val _= #close view ()
        (* Keep fixed factory charges until this private meter and the
           prepared record leave the whole fixture callee together. *)
      in (selected,legacy_size) end)
  in selected andalso logical=size(Codec.encode witness state) end) ()
fun test_checked_identity_mode enabled room action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old_enabled= !test_compact_enabled
      val old_room= !test_identity_room
      val old_chosen= !test_identity_chosen
      val old_seal= !test_identity_seal_on_publish
      val old_cleanups= !test_identity_cleanups
      val _=test_compact_enabled:=enabled
      val _=test_identity_room:=room
      val _=test_identity_chosen:=0
      val _=test_identity_seal_on_publish:=enabled
      val _=test_identity_cleanups:=[]
      val result=Exn.capture (fn()=>Thread_Attributes.with_attributes original
        (fn _=>action())) ()
      val report={chosen= !test_identity_chosen,
                  cleanups=rev(!test_identity_cleanups)}
      val _=test_compact_enabled:=old_enabled
      val _=test_identity_room:=old_room
      val _=test_identity_chosen:=old_chosen
      val _=test_identity_seal_on_publish:=old_seal
      val _=test_identity_cleanups:=old_cleanups
      val _=test_identity_report:=report
    in (Exn.release result,report) end)
fun test_checked_identity_stamp_budget action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old= !test_identity_stamp_cut
      val comparison= !Codec.comparison_budget
      val _=test_identity_stamp_cut:=true
      val result=Exn.capture (fn()=>Thread_Attributes.with_attributes original
        (fn _=>action())) ()
      val _=test_identity_stamp_cut:=old
      val _=Codec.comparison_budget:=comparison
    in Exn.release result end)
fun test_checked_identity_owner_budget action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old= !test_identity_owner_cut
      val _=test_identity_owner_cut:=true
      val result=Exn.capture (fn()=>Thread_Attributes.with_attributes original
        (fn _=>action())) ()
      val _=test_identity_owner_cut:=old
    in Exn.release result end)
fun test_checked_identity_budget limit action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old= !test_identity_work_limit
      val _=test_identity_work_limit:=limit
      val result=Exn.capture (fn()=>Thread_Attributes.with_attributes original
        (fn _=>action())) ()
      val _=test_identity_work_limit:=old
    in Exn.release result end)
fun test_checked_identity_fill_output action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old= !test_identity_fill_output
      val _=test_identity_fill_output:=true
      val result=Exn.capture(fn()=>Thread_Attributes.with_attributes original
        (fn _=>action()))()
      val _=test_identity_fill_output:=old
    in Exn.release result end)
fun test_checked_identity_output limit action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old= !Codec.V2Syntax.test_length_output_limit
      val _=Codec.V2Syntax.test_length_output_limit:=limit
      val result=Exn.capture (fn()=>Thread_Attributes.with_attributes original
        (fn _=>action())) ()
      val _=Codec.V2Syntax.test_length_output_limit:=old
    in Exn.release result end)


structure CellHintFixture = struct
open Codec
structure V=V2Syntax
fun values counter = ordered_numeric_counter(ref(numeric_core counter))
fun scratch(V.Meter{scratch,...}) = !scratch
fun oracle updates = foldl(fn(fs,t)=>foldl(fn(f,t)=>dadd f
  (1+(case Redblackmap.peek(t,f) of NONE=>0 | SOME n=>n)) t) t fs)
  (dempty Int.compare) updates
fun protected action = Thread_Attributes.with_attributes
  Thread_Attributes.no_interrupts (fn original=>let
    val old= !codec_restore_step
    val result=Exn.capture(fn()=>Thread_Attributes.with_attributes original
      (fn _=>action())) ()
    val _=codec_restore_step:=old
    val _=test_hint_publish:=(fn()=>())
  in Exn.release result end)
fun run cached uniform updates stop kind = protected(fn()=>let
  val meter=V.new_meter()
  val _=V.reserve meter 256
  val pool:count_hint_pool={enabled=ref true,live=ref 0}
  val total=ref 0
  val first=case updates of []=>[] | fs::_=>fs
  val counter=if uniform then new_uniform_counter first total
    else new_numeric_counter()
  fun visit f=f counter
  val reclaim=reclaim_numeric_hints pool (SOME meter) visit
  val events=ref []
  val _=codec_restore_step:=(fn n=>(events:=n:: !events;
    if length(!events)=stop then
      if kind=0 then raise CodecFailure(Resource "restore work")
      else if kind=1 then raise Interrupt
      else Thread.interrupt(Thread.self()) else ()))
  fun bump fs=let val prior= !total val _=total:=prior+1
    in if cached then increment_cached_features reclaim pool meter
        prior counter fs
      else increment_count_features (SOME meter) prior counter fs end
  val outcome=Exn.capture(fn()=>List.app bump updates) ()
  val got=values counter
  val _=finish_numeric_hints pool (SOME meter) visit
  val clean= !(#live pool)=0 andalso
    (case !counter of NumericCellHints _=>false | _=>true)
  val _=close_numeric_counter (SOME meter) counter
  val _=V.release meter 256
  val result=case outcome of Exn.Res()=>"ok"
    | Exn.Exn(CodecFailure(Resource name))=>name
    | Exn.Exn Interrupt=>"interrupt"
    | Exn.Exn error=>General.exnMessage error
in (got,rev(!events),result,clean andalso scratch meter=0) end)
val changes=[[~17,0,3],[~17,0,5],[~17,0,5],[0,3],[0,3,8,13],[],[5]]
fun sequences () = let
  val _=test_hint_hits:=0
  fun one uniform = let
    val actual=run true uniform changes ~1 0
    val expected=run false uniform changes ~1 0
  in actual=expected andalso #1 actual=dlist(oracle changes) andalso
    #3 actual="ok" andalso #4 actual end
in List.all one [false,true] andalso !test_hint_hits>0 end
fun growth () = let
  fun one denied=protected(fn()=>let
    val meter=V.new_meter()
    val _=V.reserve meter 256
    val pool:count_hint_pool={enabled=ref true,live=ref 0}
    val counter=new_numeric_counter()
    val alias=counter
    val _=List.app(increment_numeric_counter(SOME meter) counter) [0,1,2]
    val original=case numeric_core counter of NumericTree t=>dfind 0 t
      | _=>raise Fail "seed grew"
    val room=if denied then 0 else 8000
    val fill=V.scratch_limit-256-room
    val _=V.reserve meter fill
    fun visit f=f counter
    val reclaim=reclaim_numeric_hints pool (SOME meter) visit
    val _=test_hint_reclaims:=0
    val _=ensure_numeric_hints reclaim pool meter counter 128
    val _=increment_cached_features reclaim pool meter 0 alias [0,1,2,3]
    val same=case numeric_core counter of NumericBuckets{buckets,...}=>
        not denied andalso Array.length buckets=2 andalso
        PolyML.pointerEq(original,dfind 0 (Array.sub(buckets,
          counter_position(Array.length buckets) 0)))
      | NumericFixed t=>denied andalso PolyML.pointerEq(original,dfind 0 t)
      | _=>false
    val got=values counter=[(0,2),(1,2),(2,2),(3,1)]
    val disabled=not(!(#enabled pool)) andalso !(#live pool)=0 andalso
      !test_hint_reclaims=1
    val _=finish_numeric_hints pool (SOME meter) visit
    val _=close_numeric_counter (SOME meter) counter
    val _=V.release meter (fill+256)
  in same andalso got andalso disabled andalso scratch meter=0 end)
in one false andalso one true end
fun guards () = protected(fn()=>let
  val meter=V.new_meter() val _=V.reserve meter 256
  val pool:count_hint_pool={enabled=ref true,live=ref 0}
  val total=ref 0
  val counter=new_uniform_counter [1,2] total
  fun visit f=f counter
  val reclaim=reclaim_numeric_hints pool (SOME meter) visit
  fun bump fs=let val n= !total val _=total:=n+1
    in increment_cached_features reclaim pool meter n counter fs end
  val _=bump [1,2] val _=bump [1,2]
  val uniform=numeric_hint_capacity counter=0
  val _=bump [2,3]
  val _=test_hint_hits:=0
  val old_writes= !test_hint_writes
  val _=bump [2,3]
  val hits= !test_hint_hits=2 andalso !test_hint_writes=old_writes
  val expected=values counter=[(1,2),(2,4),(3,2)]
  val fired=ref false
  val _=codec_restore_step:=(fn _=>if !fired then () else
    (fired:=true;close_numeric_counter (SOME meter) counter))
  val stopped=Exn.capture(fn()=>bump [2,3]) ()
  val closed=case stopped of Exn.Exn(CodecFailure(Internal "closed counter"))
    =>true | _=>false
  val _=finish_numeric_hints pool (SOME meter) visit
  val _=close_numeric_counter (SOME meter) counter
  val _=V.release meter 256
in uniform andalso hits andalso expected andalso closed andalso
  !(#live pool)=0 andalso scratch meter=0 end)
fun faults () = let
  val count=foldl(fn(fs,n)=>length fs+n) 0 changes
  fun one stop kind=let
    val actual=run true false changes stop kind
    val expected=run false false changes stop kind
  in actual=expected andalso #4 actual end
in List.all(fn stop=>List.all(one stop) [0,1,2])
  (List.tabulate(count,fn i=>i+1)) andalso sequences() end
fun atomic () = protected(fn()=>let
  fun one asynchronous=let
    val meter=V.new_meter() val _=V.reserve meter 256
    val pool:count_hint_pool={enabled=ref true,live=ref 0}
    val counter=new_numeric_counter()
    fun visit f=f counter
    val reclaim=reclaim_numeric_hints pool (SOME meter) visit
    val _=increment_cached_features reclaim pool meter 0 counter [1]
    val _=test_hint_publish:=(fn()=>if asynchronous then
      Thread.interrupt(Thread.self()) else raise Interrupt)
    val outcome=Exn.capture(fn()=>increment_cached_features reclaim pool
      meter 1 counter [2]) ()
    val _=test_hint_publish:=(fn()=>())
    val _=increment_cached_features reclaim pool meter 2 counter [2]
    val exact=values counter=[(1,1),(2,2)]
    val interrupted=case outcome of Exn.Exn Interrupt=>true | _=>false
    val _=finish_numeric_hints pool (SOME meter) visit
    val _=close_numeric_counter (SOME meter) counter
    val _=V.release meter 256
  in exact andalso interrupted andalso scratch meter=0 end
in one false andalso one true end)
end
fun test_cell_hint_sequences () = CellHintFixture.sequences()
fun test_cell_hint_growth () = CellHintFixture.growth()
fun test_cell_hint_guards () = CellHintFixture.guards()
fun test_cell_hint_faults () = CellHintFixture.faults()
fun test_cell_hint_atomic () = CellHintFixture.atomic()

fun test_neutral_mode enabled action = let
  val prior = !test_neutral_disabled
  val _ = test_neutral_disabled := not enabled
  val _ = test_neutral_hits := 0
  val _ = test_neutral_misses := 0
  val result = Exn.capture action ()
  val _ = test_neutral_disabled := prior
in (Exn.release result,!test_neutral_hits,!test_neutral_misses) end

fun test_neutral_sharing ctx wire mode = codec_guard Codec.limit (fn()=>let
  val meter = Codec.V2Syntax.new_meter ()
  val arena = Codec.V2Syntax.parse meter {owner=wire,start=0,len=size wire}
  val prepared = Codec.V2Syntax.prepare meter arena
  val Context {compatibility=descriptor,...} = ctx
  val other = valOf(List.find (fn text=>text<>descriptor)
    (Vector.foldr (op ::) [] (#atoms arena)))
  val _=if mode=8 then hhAuthority.fixture_available false else ()
  val proof = Codec.new_v2_certificates (fn()=>()) ctx prepared
  val _=hhAuthority.fixture_available true
  val Codec.V2Syntax.Meter {scratch,...} = meter
  val base = #test_charge proof ()
  val initial = !scratch
  val _ = test_neutral_hits := 0
  val _ = test_neutral_misses := 0
  fun get name = #neutral proof name 0
  fun use name value = #use_neutral proof name 0 value
  fun rejected result = case result of
      Exn.Exn (CodecFailure (Internal _))=>true | _=>false
  fun evict () = let
    val amount = Codec.V2Syntax.scratch_limit- !scratch+1
    val _ = Codec.V2Syntax.reserve meter amount
  in Codec.V2Syntax.release meter amount end
  val result = Exn.capture (fn()=>case mode of
      0=>let val first=get descriptor val second=get descriptor
        in use descriptor first; use descriptor second;
          !test_neutral_hits=1 andalso !test_neutral_misses=1 end
    | 1=>let
        val first=get descriptor
        val foreign=get other
        val again=get descriptor
        val cached=get descriptor
      in use descriptor first; use other foreign; use descriptor again;
        use descriptor cached;
        rejected(Exn.capture (use other) cached) andalso
        !test_neutral_hits=1 andalso !test_neutral_misses=3 end
    | 2=>let
        val _=test_neutral_force_deny:=true
        val first=get descriptor
        val _=test_neutral_force_deny:=false
        val _=use descriptor first
      in #test_charge proof()=base andalso
        !test_neutral_hits=0 andalso !test_neutral_misses=1 end
    | 3=>let
        val first=get descriptor
        val _=evict()
        val second=get descriptor
      in use descriptor first; use descriptor second;
        #test_charge proof()=0 andalso !test_neutral_hits=0 andalso
        !test_neutral_misses=2 end
    | 4=>let
        val fired=ref false
        val _=test_neutral_probe:=(fn at=>if at="admit" then
          (fired:=true;evict()) else ())
        val first=get descriptor
        val _=test_neutral_probe:=(fn _=>())
      in use descriptor first; !fired andalso #test_charge proof()=0 end
    | 5=>let
        val first=get descriptor
        val _=Context.restore(Context.snapshot())
        val result=Exn.capture get descriptor
      in case result of Exn.Exn(CodecFailure(Unauthorized _))=>true
        | _=>false end
    | 9=>let
        val first=get descriptor
        val copy=String.implode(List.tabulate(size descriptor,
          fn i=>String.sub(descriptor,i)))
        fun limited maximum = let
          val previous= !codec_compare_steps
          val steps=ref 0
          val _=codec_compare_steps:=(fn()=>
            (steps:= !steps+1;if !steps>maximum then
              raise CodecFailure(Resource "comparison work") else ()))
          val outcome=Exn.capture get copy
          val _=codec_compare_steps:=previous
        in case outcome of
            Exn.Exn(CodecFailure(Resource "comparison work"))=>true
          | _=>false end
        val lookup=limited 0
        val property=limited 1
        val previous= !codec_compare_bytes
        val prior_cache= !codec_compare_cache
        val _=codec_compare_cache:=NONE
        val _=codec_compare_bytes:=(fn _=>raise Interrupt)
        val stopped=Exn.capture get copy
        val _=codec_compare_bytes:=previous
        val _=codec_compare_cache:=prior_cache
        val _=use descriptor first
        val fresh=get copy
      in use copy fresh;
        lookup andalso property andalso
        (case stopped of Exn.Exn Interrupt=>true | _=>false) andalso
        !test_neutral_misses=1 end
    | kind=>if kind=6 orelse kind=7 then let
        val _=test_neutral_probe:=(fn at=>if at="admit" then
          (if kind=6 then raise Interrupt else raise Fail "neutral allocation")
          else ())
        val stopped=Exn.capture get descriptor
        val balanced= #test_charge proof()=base andalso !scratch=initial
        val _=test_neutral_probe:=(fn _=>())
        val fresh=get descriptor
      in use descriptor fresh; balanced andalso
        (case stopped of Exn.Exn Interrupt=>kind=6
          | Exn.Exn(Fail "neutral allocation")=>kind=7 | _=>false) end
      else if kind=8 then let val first=get descriptor
        val second=get descriptor
      in use descriptor first; use descriptor second;
        #test_charge proof()=0 andalso
        !test_neutral_hits=0 andalso !test_neutral_misses=2 end
      else false) ()
  val _=test_neutral_probe:=(fn _=>())
  val _=test_neutral_disabled:=false
  val _=test_neutral_force_deny:=false
  val _= #close proof ()
in Exn.release result end) ()

end
SML
mv "$stage/scan.sml" "$stage/hhLearnDelta.sml"
python3 "$here/scalar-goal-inject.py" "$stage"
python3 "$here/stream-goal-inject.py" "$stage"
python3 "$here/type-id-inject.py" "$stage"
python3 "$here/arity-proof-inject.py" "$stage"
python3 "$here/scope-proof-inject.py" "$stage"
python3 "$here/dense-scope-inject.py" "$stage"
python3 "$here/packed-dense-inject.py" "$stage"
python3 "$here/compact-scope-inject.py" "$stage"
python3 "$here/balanced-scope-inject.py" "$stage"
python3 "$here/count-frequency-inject.py" "$stage"
python3 "$here/nohint-inject.py" "$stage"
python3 "$here/count-batch-inject.py" "$stage"
python3 "$here/logical-controls-inject.py" "$stage"
python3 "$here/unit-index-step-inject.py" "$stage"
python3 "$here/compact-observation-inject.py" "$stage"
python3 "$here/graph-nodes-inject.py" "$stage"
python3 "$here/symbol-byte-inject.py" "$stage"
python3 "$here/joint-scope-inject.py" "$stage"
python3 "$here/live-symbol-inject.py" "$stage"
python3 "$here/layout-visits-inject.py" "$stage"
python3 "$here/owned-step-inject.py" "$stage"
python3 "$here/feature-hash-set-inject.py" "$stage"
python3 "$here/parsed-term-pack-inject.py" "$stage"
python3 "$here/stream-fusion-inject.py" "$stage"
python3 "$here/control-length-inject.py" "$stage"
cat > "$stage/Holmakefile" <<MAKE
INCLUDES = $HOLDIR/src/holyhammer $HOLDIR/src/AI/machine_learning/reference
hhLearnDelta.uo: hhAuthority.uo
hhNBData.uo: hhLearnDelta.uo hhNB.uo
selftest.uo: hhLearnDelta.uo hhAuthority.uo hhNB.uo hhNBData.uo
CRCProviderRestart.uo: hhLearnDelta.uo hhAuthority.uo
crc-save-selftest.uo: CRCProviderRestart.uo
crc-restart-selftest.uo: CRCProviderRestart.uo
MAKE
cd "$stage"
"$HOLDIR/bin/Holmake" "--holdir=$HOLDIR" \
  "--holstate=$HOLDIR/bin/hol.state" --no_prereqs \
  selftest.uo crc-save-selftest.uo crc-restart-selftest.uo
# One small provider/compact-owner child, before any large selftest globals.
set +e
HH_CRC_CHILD="$stage/crc-provider.state" "$HOLDIR/bin/hol" \
  --gcthreads=1 --maxheap=1024 run \
  "--holstate=$HOLDIR/bin/hol.state" crc-save-selftest \
  > "$stage/crc-save.log" 2>&1
crc_status=$?
printf '%s\n' "$crc_status" > "$stage/crc-save.exit"
set -e
if [ "$crc_status" -ne 0 ]; then
  cat "$stage/crc-save.log" >&2
  exit "$crc_status"
fi
set +e
HH_CRC_CHILD="$stage/crc-provider.state" "$HOLDIR/bin/hol" \
  --gcthreads=1 --maxheap=1024 run \
  --holstate="$stage/crc-provider.state" crc-restart-selftest \
  > "$stage/crc-restart.log" 2>&1
crc_status=$?
printf '%s\n' "$crc_status" > "$stage/crc-restart.exit"
set -e
if [ "$crc_status" -ne 0 ]; then
  cat "$stage/crc-restart.log" >&2
  exit "$crc_status"
fi
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run \
  "--holstate=$HOLDIR/bin/hol.state" selftest
