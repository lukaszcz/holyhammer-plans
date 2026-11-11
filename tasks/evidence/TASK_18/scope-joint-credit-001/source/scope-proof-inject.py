"""Private scope proof observations in the existing codec fixture."""
from pathlib import Path
import sys


def before_end(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'


stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent
p = stage / 'hhLearnDelta.sml'
s = p.read_text()


def replace(old, new):
    global s
    assert s.count(old) == 1, (old, s.count(old))
    s = s.replace(old, new)


replace('  type closed_scope_data =',
        '  val test_scope_hits = ref 0\n'
        '  val test_scope_publish_probe = ref\n'
        '    (fn (_ : string * int) => ())\n  type closed_scope_data =')
replace('(work:= !work+n-1;loose:=0)',
        '(test_scope_hits:= !test_scope_hits+1;\n'
        '                 work:= !work+n-1;loose:=0)')
replace('''                (Array.update(counts,at,0);
                 Array.update(keys,at,id);
                 Array.update(heights,at,!height);
                 Array.update(counts,at,!nodes))''',
        '''                ((!test_scope_publish_probe)("before",id);
                 Array.update(counts,at,0);
                 (!test_scope_publish_probe)("invalidated",id);
                 Array.update(keys,at,id);
                 (!test_scope_publish_probe)("key",id);
                 Array.update(heights,at,!height);
                 (!test_scope_publish_probe)("height",id);
                 Array.update(counts,at,!nodes);
                 (!test_scope_publish_probe)("after",id))''')
replace('''                (Array.update(heights,id,!height);
                 Array.update(counts,id,!nodes))''',
        '''                ((!test_scope_publish_probe)("dense-before",id);
                 Array.update(heights,id,!height);
                 (!test_scope_publish_probe)("dense-height",id);
                 Array.update(counts,id,!nodes);
                 (!test_scope_publish_probe)("dense-after",id))''')
replace('                Array.update(values,id,'
        '!nodes*packed_scope_radix+ !height)',
        '''                ((!test_scope_publish_probe)("dense-before",id);
                 (!test_scope_publish_probe)("dense-height",id);
                 Array.update(values,id,!nodes*packed_scope_radix+ !height);
                 (!test_scope_publish_probe)("dense-after",id))''')
replace('''                (Array.update(values,at,0);
                 Array.update(keys,at,id);
                 Array.update(values,at,!nodes*packed_scope_radix+ !height))''',
        '''                ((!test_scope_publish_probe)("before",id);
                 Array.update(values,at,0);
                 (!test_scope_publish_probe)("invalidated",id);
                 Array.update(keys,at,id);
                 (!test_scope_publish_probe)("key",id);
                 (!test_scope_publish_probe)("height",id);
                 Array.update(values,at,!nodes*packed_scope_radix+ !height);
                 (!test_scope_publish_probe)("after",id))''')
replace('    fun allocate_closed_scopes_with_credit meter count credit slot =',
        '    val test_scope_enabled = ref true\n'
        '    val test_scope_dense = ref true\n'
        '    val test_scope_packed = ref false\n'
        '    val test_scope_fixture_dense = ref false\n'
        '    val test_scope_capacity = ref (NONE : int option)\n'
        '    val test_scope_override = ref\n'
        '      (NONE : closed_scope_data option ref option)\n'
        '    val test_scope_probe = ref (fn (_ : string) => ())\n'
        '    fun allocate_closed_scopes_with_credit meter count credit slot =')
replace('val capacity=Int.min(count,#observations limits)',
        'val capacity=case !test_scope_capacity of SOME n=>n\n'
        '          | NONE=>Int.min(count,#observations limits)')
# A forced one-slot oracle remains one ACTUAL slot, not four slots.
replace('''          Int.min(count,Int.min(fanout*capacity,Array.maxLen-1))''',
        '''          (case !test_scope_capacity of SOME n=>n
           | NONE=>Int.min(count,Int.min(fanout*capacity,Array.maxLen-1)))''')
replace('if Option.isSome(!slot) then () else let\n'
        '        fun allocate amount make',
        'if not(!test_scope_enabled) orelse Option.isSome(!slot) then ()\n'
        '      else let\n        fun allocate amount make')
replace('val packed_dense=case Int.maxInt of NONE=>false',
        'val packed_dense= !test_scope_packed andalso\n'
        '          (case Int.maxInt of NONE=>false')
replace('IntInf.fromInt maximum>=17184067584',
        'IntInf.fromInt maximum>=17184067584)')
replace('val dense_fits=dense_hooks andalso count>0 andalso',
        'val dense_fits= !test_scope_dense andalso dense_hooks andalso\n'
        '          count>0 andalso')
replace('else (paid:=true;slot:=SOME',
        'else (paid:=true;(!test_scope_probe) "paid";slot:=SOME')
replace('height=ref 0,charge=amount};true)))()',
        'height=ref 0,charge=amount};\n'
        '                 (!test_scope_probe) "installed";true)))()')
replace('(paid:=false;slot:=NONE;release meter amount)',
        '(paid:=false;slot:=NONE;release meter amount;\n'
        '             (!test_scope_probe) "refunded")')
# Preserve symbol-specific admission measurements; account every helper when
# the existing assertion checks whole-owner eviction/refund.
replace('test_charge=fn () => !symbol_charge,',
        'test_charge=fn () => !symbol_charge,\n'
        '        test_scope_dense_mode=fn()=>case !closed_scopes of\n'
        '            SOME{storage=DenseScopes _,...}=>true\n'
        '          | SOME{storage=PackedDenseScopes _,...}=>true | _=>false,\n'
        '        test_scope_fee=fn()=>case !closed_scopes of NONE=>0\n'
        '          | SOME {charge,...}=>charge,\n'
        '        test_total_charge=fn()=> !symbol_charge+\n'
        '          (case !arity_proofs of NONE=>0\n'
        '            | SOME owner=> #charge owner)+\n'
        '          (case !closed_scopes of NONE=>0\n'
        '            | SOME {charge,...}=>charge),')
replace('fun eviction ctx wire = with_scope ctx wire (fn (meter,proof) => let\n'
        '  val base= #test_charge proof ()',
        'fun eviction ctx wire = with_scope ctx wire (fn (meter,proof) => let\n'
        '  val base= #test_total_charge proof ()')
# Reuse the independent existing cap generator with only its private layout
# supplied by a real prepaid cache, not a copied scope implementation.
replace('(PrecheckedLayout owner)\n  fun define i parts=',
        '(case !V2Syntax.test_scope_override of NONE=>PrecheckedLayout owner\n'
        '      | SOME slot=>ScopedPrecheckedLayout(owner,slot))\n'
        '  fun define i parts=')
p.write_text(before_end(s, (here / 'scope-proof-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
names = ['semantics', 'collision', 'work', 'hooks', 'limits', 'allocation',
         'replacement', 'publication']
p.write_text(before_end(p.read_text(), ''.join(
    '  val test_scope_proofs_' + n + ' : unit -> bool\n' for n in names) +
    '  val test_scope_proofs_owner : context -> string -> bool\n'))
p = stage / 'selftest.sml'
p.write_text(before_end(p.read_text(), '''
val _=check "scope proofs: closed sharing, environments and open Bound checks"
  (D.test_scope_proofs_semantics())
val _=check "scope proofs: exact slot collisions and denial use old semantics"
  (D.test_scope_proofs_collision())
val _=check "scope proofs: successful reuse lowers actual expansion work"
  (D.test_scope_proofs_work())
val _=check "scope proofs: custom hooks keep old trace and IRQ retry"
  (D.test_scope_proofs_hooks())
val _=check "scope proofs: expanded-node and depth failure frontiers remain"
  (D.test_scope_proofs_limits())
val _=check "scope proofs: exact admission, faults and queued IRQ refund"
  (D.test_scope_proofs_allocation())
val _=check "scope proofs: existing owner evicts, disables and closes hints"
  (D.test_scope_proofs_owner (v2c_context "scope owner") symbol_inner)
val _=check "scope proofs: larger collisions replace, ties retain and reuse"
  (D.test_scope_proofs_replacement())
val _=check "scope proofs: interrupted publication is atomic and retryable"
  (D.test_scope_proofs_publication())
'''))
