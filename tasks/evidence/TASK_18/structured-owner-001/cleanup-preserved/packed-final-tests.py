from pathlib import Path
p=Path('src/holyhammer/delta-codec-test/checked-identity-inject.py');s=p.read_text()
anchor="    replace('val test_compact_enabled = ref false\\n',"
extra='''    globals += 'val test_packed_enabled = ref true\\n'
'''
assert anchor in s;s=s.replace(anchor,extra+anchor)
anchor="    replace('''      in factory+future"
# Add scope-bounded checkpoints, each on a single exact production spelling.
addition='''    replace('val use_packed=compact_allowed andalso',
            'val use_packed=compact_allowed andalso !test_packed_enabled andalso')
    replace('              (#enable builder ();',
            '              (#enable builder ();\\n               (!test_identity_probe) "packed-enabled";')
    replace('            fun word n = let',
            '            fun word n = let\\n              val _=(!test_identity_probe) "packed-word"')
    replace('              val value=copy ()',
            '              val _=(!test_identity_probe) "packed-copy-before"\\n              val value=copy ()\\n              val _=(!test_identity_probe) "packed-copy-after"')
    replace('        val values=copied ()',
            '        val _=(!test_identity_probe) "packed-directory-before"\\n        val values=copied ()\\n        val _=(!test_identity_probe) "packed-directory-after"')
    replace('      val values=copy ()',
            '      val _=(!test_identity_probe) "packed-facts-before"\\n      val values=copy ()\\n      val _=(!test_identity_probe) "packed-facts-after"')
    replace('            val _=Option.app (fn {quota,...}=>quota(!scratch,!peak))',
            '            val _=(!test_identity_probe) "packed-quota-before"\\n            val _=Option.app (fn {quota,...}=>quota(!scratch,!peak))')
    replace('          in owner_seal:=NONE end)',
            '          in owner_seal:=NONE;\\n             (!test_identity_probe) "packed-quota-after" end)')
'''
# place before first compact_room replace
assert anchor in s;s=s.replace(anchor,addition+anchor)
p.write_text(s)
p=Path('src/holyhammer/delta-codec-test/run.sh');s=p.read_text()
s=s.replace('  val test_packed_programs : string -> bool','  val test_packed_mode : bool -> (unit -> \'a) -> \'a\n  val test_packed_workspace : unit -> bool\n  val test_packed_programs : string -> bool',1)
s=s.replace('fun test_checked_identity_last () = !test_identity_report','''fun test_packed_mode enabled action = let
  val old= !test_packed_enabled
  val _=test_packed_enabled:=enabled
  val result=Exn.capture action ()
  val _=test_packed_enabled:=old
in Exn.release result end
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
fun test_checked_identity_last () = !test_identity_report''',1)
p.write_text(s)
p=Path('src/holyhammer/delta-codec-test/selftest.sml');s=p.read_text();suffix='''\nval _=check "packed programs: every constructor, exact bytes/ranks/logical size"
  (D.test_packed_programs (#wire v2_constructor_result))
val _=check "packed programs: framed controls and duplicate raw features"
  (D.test_packed_programs (#wire v2_collision_result))
'''
assert s.endswith('end\n'+suffix);s=s[:-len('end\n'+suffix)]+suffix
s+='''
val _=check "packed owner: admission, eager denial and closed pure keys agree"
  (let
    val data=ci_saved()
    val events=ref ([]:string list)
    val _=D.test_checked_identity_probe(fn event=>events:=event:: !events)
    val actual= #1(ci_load true NONE data v2c_second)
    val _=D.test_checked_identity_probe(fn _=>())
    val packed=List.exists(fn event=>event="packed-enabled") (!events)
    val eager= #1(D.test_packed_mode false
      (fn()=>ci_load true NONE (ci_saved()) v2c_second))
    val tiny_events=ref ([]:string list)
    val _=D.test_checked_identity_probe
      (fn event=>tiny_events:=event:: !tiny_events)
    val tiny=ci_load true NONE (cmf_simple()) v2c_second
    val _=D.test_checked_identity_probe(fn _=>())
    val denied=not(List.exists(fn event=>event="packed-enabled")
      (!tiny_events))
  in packed andalso denied andalso #chosen(#2 tiny)=1 andalso
    cmf_same_bytes actual eager andalso ci_cold data end)
fun pi_fault event kind = let
  val data=ci_saved()
  val baseline= #1(D.test_packed_mode false
    (fn()=>ci_load true NONE (ci_saved()) v2c_second))
  val fired=ref false
  val _=D.test_checked_identity_probe(fn at=>
    if at=event andalso not(!fired) then (fired:=true;
      if kind=0 then raise Fail "packed fault"
      else if kind=1 then raise Interrupt
      else Thread.interrupt(Thread.self())) else ())
  val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
    Thread_Attributes.private_interrupts
    (fn _=>ci_load true NONE data v2c_second))()
  val stats=D.test_checked_identity_last()
  val _=D.test_checked_identity_probe(fn _=>())
  val cause=case result of
      Exn.Exn(D.CodecFailure(D.Malformed "packed fault"))=>kind=0
    | Exn.Exn Interrupt=>kind<>0 | _=>false
  val cold=ci_cold data
  val retry= #1(ci_load true NONE data v2c_second)
  val good= !fired andalso cause andalso cold andalso
    #chosen stats=1 andalso ci_clean stats andalso
    cmf_same_bytes retry baseline
in if good then true else
  (print("packed fault: "^event^" kind="^Int.toString kind^
    " fired="^Bool.toString(!fired)^" cause="^Bool.toString cause^
    " clean="^Bool.toString(ci_clean stats)^"\\n");false) end
val _=check "packed owner: compiler/seal faults and IRQs refund and retry"
  (List.all(fn event=>List.all(pi_fault event) [0,1,2])
    ["packed-word","packed-copy-before","packed-copy-after",
     "packed-directory-before","packed-directory-after",
     "packed-facts-before","packed-facts-after",
     "packed-quota-before","packed-quota-after"])
val _=check "packed owner: independent sealed workspace keeps exact capacity"
  (D.test_packed_workspace())
end
''';p.write_text(s)
