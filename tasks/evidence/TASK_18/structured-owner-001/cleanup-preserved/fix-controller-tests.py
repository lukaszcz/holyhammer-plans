from pathlib import Path
p=Path('src/holyhammer/delta-codec-test/run.sh');s=p.read_text().replace('  val test_packed_workspace : unit -> bool','  val test_packed_controller : unit -> bool\n  val test_packed_workspace : unit -> bool',1)
helper='''fun test_packed_controller () = let
  structure V=Codec.V2Syntax
  fun one room kind = let
    val meter as V.Meter {scratch,...}=V.new_meter()
    val initial=V.scratch_limit-room
    val _=V.reserve meter initial
    val entered=ref false
    val live=ref false
    val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.private_interrupts (fn _=>
        V.with_program_controller meter (fn()=>
          (entered:=true;live:=true;
           let val outcome=Exn.capture(fn()=>
             if kind=0 then () else if kind=1 then raise Fail "controller"
             else if kind=2 then raise Interrupt
             else Thread.interrupt(Thread.self()))()
               val _=live:=false
           in Exn.release outcome end))))()
    val expected=if room<1024 then
        (case result of Exn.Exn(CodecFailure(Resource "v2 scratch"))=>true
          | _=>false) andalso not(!entered) andalso !scratch=initial
      else if kind=0 then
        (case result of Exn.Res _=>true | _=>false) andalso
          !scratch=initial+1024
      else (case result of Exn.Exn(Fail "controller")=>kind=1
          | Exn.Exn Interrupt=>kind>1 | _=>false) andalso !scratch=initial
  in expected andalso not(!live) end
in one 1023 0 andalso List.all(one 1024) [0,1,2,3] end
'''
# Module aliases cannot occur in expression lets; use the qualified name.
helper=helper.replace('  structure V=Codec.V2Syntax\n','').replace('V.','Codec.V2Syntax.')
assert s.count('fun test_packed_workspace () = let')==1
s=s.replace('fun test_packed_workspace () = let',helper+'fun test_packed_workspace () = let')
p.write_text(s)
p=Path('src/holyhammer/delta-codec-test/selftest.sml');s=p.read_text();assert s.endswith('end\n');s=s[:-4]+'''val _=check "packed controller: exact early bound and fault/IRQ unwind"
  (D.test_packed_controller())
end
''';p.write_text(s)
