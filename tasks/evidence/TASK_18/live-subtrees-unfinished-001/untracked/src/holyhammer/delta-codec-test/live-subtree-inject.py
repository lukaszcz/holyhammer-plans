"""Actual subtree proof/loan checks through the existing codec fixture."""
from pathlib import Path
import sys
stage=Path(sys.argv[1]);here=Path(__file__).resolve().parent

def append(text,extra):
    assert text.endswith('end\n')
    return text[:-4]+extra+'\nend\n'

p=stage/'hhLearnDelta.sml';s=p.read_text()
def replace(a,b):
    global s
    assert s.count(a)==1,(a,s.count(a))
    s=s.replace(a,b)

replace('  fun new_v2_certificates_source source prepared = let','''  val test_live_subtree_old=ref false
  val test_live_subtree_calls=ref 0
  val test_live_subtree_nodes=ref 0
  val test_live_subtree_old_nodes=ref 0
  val test_live_subtree_hits=ref 0
  val test_live_subtree_fault=ref(0,0)
  val test_live_subtree_trace=ref([]:int list)
  val test_live_subtree_length_noop= !V2Syntax.test_length_event
  val test_live_subtree_v2_noop= !test_v2_probe
  val test_live_subtree_identity_noop= !test_identity_probe
  val test_live_subtree_symbol_noop= !test_symbol_byte_probe
  fun test_live_subtree_event clear stage =
    if #1(!test_live_subtree_fault)<>stage then () else let
      val kind= #2(!test_live_subtree_fault)
      val _=test_live_subtree_fault:=(0,0)
    in if kind=1 then raise Interrupt
       else if kind=2 then Thread.interrupt(Thread.self())
       else if kind=3 then hhAuthority.fixture_dirty true
       else if kind=4 then clear() else () end
  fun new_v2_certificates_source source prepared = let''')
replace('if (test_live_symbol_calls:= !test_live_symbol_calls+1; live_subtrees_available()) then', '''if (test_live_symbol_calls:= !test_live_symbol_calls+1;
                not(!test_live_subtree_old) andalso
                PolyML.pointerEq(!V2Syntax.test_length_event,
                  test_live_subtree_length_noop) andalso
                PolyML.pointerEq(!test_v2_probe,test_live_subtree_v2_noop)
                andalso PolyML.pointerEq(!test_identity_probe,
                  test_live_subtree_identity_noop) andalso
                PolyML.pointerEq(!test_symbol_byte_probe,
                  test_live_subtree_symbol_noop) andalso
                live_subtrees_available()) then''')
replace('''        else (check_current();generation= !symbol_generation andalso
          Word8.andb(symbol_bits i,0w2)=0w2)''','''        else (test_live_subtree_hits:= !test_live_subtree_hits+1;
          check_current();generation= !symbol_generation andalso
          Word8.andb(symbol_bits i,0w2)=0w2)''')
replace('''          val (ids,paid)= V2Syntax.materialized_symbols view goal''','''          val (ids,paid)= V2Syntax.materialized_symbols view goal
          val _=test_live_subtree_old_nodes:= !test_live_subtree_old_nodes+
            paid div 64''')
replace('''          val paid=ref 0
          fun consume () = let''','''          val paid=ref 0
          val _=test_live_subtree_calls:= !test_live_subtree_calls+1
          fun consume () = let''')
replace('''            val _=paid:=amount
          in Thread_Attributes.with_attributes original (fn _=>let''','''            val _=test_live_subtree_event clear_symbols 9
            val _=paid:=amount
            val _=test_live_subtree_nodes:= !test_live_subtree_nodes+
              amount div 64
            val _=test_live_subtree_event clear_symbols 10
          in Thread_Attributes.with_attributes original (fn _=>let
            val _=test_live_subtree_event clear_symbols 1''')
replace('''            val _=register_arities now ids
            val _=List.app activate ids
            val _=check_current()''','''            val _=register_arities now ids
            val _=test_live_subtree_event clear_symbols 2
            val _=List.app activate ids
            val _=test_live_subtree_event clear_symbols 3
            val _=check_current()
            val _=test_live_subtree_event clear_symbols 4''')
replace('''                List.app (remember_subtree generation) ids)''','''                List.app (fn i=>(remember_subtree generation i;
                  test_live_subtree_event clear_symbols 5)) ids)''')
replace('''        test_activate=activate,test_count=proposed,''','''        test_subtree_bits=symbol_bits,
        test_subtree_available=live_subtrees_available,
        test_activate=activate,test_count=proposed,''')
replace('''val _ = test_symbol_activations := !test_symbol_activations+1
              val _ = #activate graph i''','''val _ = test_symbol_activations := !test_symbol_activations+1
              val _=test_live_subtree_trace:=i:: !test_live_subtree_trace
              val _ = #activate graph i''')
p.write_text(append(s,(here/'live-subtree-fixture.sml').read_text()))
p=stage/'hhLearnDelta.sig';p.write_text(append(p.read_text(),''.join(
  '  val test_live_subtree_'+name+' : unit -> bool\n' for name in
  ['overlap','fallback','eviction','faults','quotas','semantics','public'])))
p=stage/'selftest.sml';p.write_text(append(p.read_text(),
  (here/'live-subtree-selftest.sml').read_text()))
