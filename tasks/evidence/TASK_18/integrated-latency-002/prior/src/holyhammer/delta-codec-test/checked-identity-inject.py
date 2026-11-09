"""Private compact-owner controls for the existing codec selftest harness."""

def inject(source):
    def replace(old, new):
        nonlocal source
        assert source.count(old) == 1, (old, source.count(old))
        source = source.replace(old, new, 1)

    globals = '''val test_identity_room = ref (NONE : int option)
val test_identity_work_limit = ref (NONE : int option)
val test_identity_seal_on_publish = ref false
val test_identity_stamp_cut = ref false
val test_identity_owner_cut = ref false
val test_identity_probe = ref (fn (_ : string) => ())
val test_identity_fill_output = ref false
val test_identity_view_refunded = ref false
val test_identity_chosen = ref 0
val test_identity_cleanups = ref ([] : (int * int * int) list)
val test_identity_report = ref
  {chosen=0,cleanups=[] : (int * int * int) list}
'''
    replace('val test_compact_enabled = ref false\n',
            'val test_compact_enabled = ref false\n' + globals)
    replace('''      in factory+future<=IntInf.fromInt(scratch_limit- !scratch) end''',
            '''        val available=case !test_identity_room of NONE=>
              scratch_limit- !scratch
          | SOME cap=>Int.min(cap,scratch_limit- !scratch)
      in factory+future<=IntInf.fromInt available end''')
    replace('''      fun compare (a,b)=operation(fn (_,left,right)=>let
        val _=tick ()''',
            '''      fun compare (a,b)=operation(fn (_,left,right)=>let
        val _=(!test_identity_probe) "compare"
        val _=tick ()''')
    replace('''                fun validate (false,i)=ignore(#binding view i)
                  | validate (true,i)=ignore(#document view i)''',
            '''                fun render make=let
                  val _=(!test_identity_probe) "emit"
                  val _=if !test_identity_fill_output then
                    (case meter of Meter {output,...}=>output:=2147483647)
                    else ()
                  val value=make()
                  val _=(!test_identity_probe) "emitted"
                in ignore value end
                fun validate (false,i)=render(fn()=> #binding view i)
                  | validate (true,i)=render(fn()=> #document view i)''')
    replace('''            (storage:=NONE;release meter (128+16*node_count+16*cache_count)))''',
            '''            (storage:=NONE;
             (!test_identity_probe) "materializer-cleared";
             release meter (128+16*node_count+16*cache_count);
             test_identity_view_refunded:=true))''')
    replace('''      compare=fn(i,j)=>codec_string_compare(text i,text j),''',
            '''      compare=fn(i,j)=>
        ((!test_identity_probe) "compare";
         codec_string_compare(text i,text j)),''')
    replace('''      val row_owned=ref 0''',
            '''      val row_owned=ref 0
      val test_cursor_closed=ref false
      val _=test_identity_view_refunded:=false''')
    replace('''      val _=Option.app (fn _=> #close view ()) compact''',
            '''      val _=Option.app (fn _=>
        (#close view ();test_cursor_closed:=true;
         (!test_identity_probe) "cursor-closed")) compact''')
    start=source.index('      fun prepare_with compact_allowed')
    stop=source.index('      fun prepare meter arena=',start)
    prefix,body,suffix=source[:start],source[start:stop],source[stop:]
    old='''        val outcome=Exn.capture (fn()=>
          Thread_Attributes.with_attributes original'''
    assert body.count(old)==1
    body=body.replace(old,'''        val outcome=Exn.capture (fn()=>
          ((case compact of NONE=>() | SOME _=>
             (test_identity_chosen:= !test_identity_chosen+1;
              (!test_identity_probe) "installed"));
           Thread_Attributes.with_attributes original''',1)
    old='''payload=payload,meter=meter,compact=compact} end)) ()'''
    assert body.count(old)==1
    body=body.replace(old,
        'payload=payload,meter=meter,compact=compact} end))) ()',1)
    old='''            (case compact of NONE=>() | SOME virtual=>
              (ignore(Exn.capture (#close virtual) ());
               ignore(Exn.capture (release meter) factory_charge));
             ignore(Exn.capture (#close view) ());
             Exn.reraise error)'''
    assert body.count(old)==1
    body=body.replace(old,'''            (case compact of NONE=>() | SOME virtual=>let
               val Meter {scratch,...}=meter
               val held_before= !scratch
               val owned= #charge virtual+factory_charge+ #storage_fee view
               val _=ignore(Exn.capture (#close virtual) ())
               val _=ignore(Exn.capture (release meter) factory_charge)
               val _=ignore(Exn.capture (#close view) ())
             in test_identity_cleanups:=
               (held_before,owned,!scratch):: !test_identity_cleanups end;
             Exn.reraise error)''',1)
    source=prefix+body+suffix
    replace('''      val compact_owner=Option.map
        (fn _=>checked_identity_owner meter ctx (#current proofs) arena view)
        compact''',
            '''      val compact_owner=Option.map
        (fn _=>checked_identity_owner meter ctx (#current proofs) arena view)
        compact
      val _=if is_compact andalso !test_identity_owner_cut then
        V2Syntax.test_identity_seal meter else ()
      val _=if is_compact then (!test_identity_probe) "owner" else ()''')
    replace('''    in Array.update(facts,i,SOME fact) end''',
            '''    in Array.update(facts,i,SOME fact);
       (!test_identity_probe) "matched" end''')
    replace('''      val (table,proofs) = checked_rows ()''',
            '''      val (table,proofs) = checked_rows ()
      val _=if is_compact then (!test_identity_probe) "rows" else ()''')
    replace('''      val _ = (!test_v2_probe) "workspace-after"''',
            '''      val _ = (!test_v2_probe) "workspace-after"
      val _=if is_compact then (!test_identity_probe) "released" else ()''')
    old='''      val _ = #current proofs ()
    in loaded end) ()'''
    new='''      val _=if is_compact then (!test_identity_probe) "replayed" else ()
      val _ = #current proofs ()
      val _=if is_compact andalso !test_identity_seal_on_publish then
        V2Syntax.test_identity_seal meter else ()
    in loaded end) ()'''
    replace(old,new)
    replace('''              val _=ignore(Exn.capture (#close virtual) ())
              val _=ignore(Exn.capture (#close view) ())
              val _=ignore(Exn.capture (V2Syntax.release meter)
                (8192+V2Syntax.checked_text_charge arena))''',
            '''              val V2Syntax.Meter {scratch,...}=meter
              val held_before= !scratch
              val owned=(if !test_identity_view_refunded then 0 else #storage_fee view)+
                8192+V2Syntax.checked_text_charge arena+ !row_owned
              val _=ignore(Exn.capture (#close virtual) ())
              val _=ignore(Exn.capture (#close view) ())
              val _=ignore(Exn.capture (V2Syntax.release meter)
                (8192+V2Syntax.checked_text_charge arena))''')
    replace('''              val _=row_owned:=0
            in () end)''',
            '''              val _=row_owned:=0
              val _=test_identity_cleanups:=
                (held_before,owned,!scratch):: !test_identity_cleanups
            in () end)''')
    stamp='    val projection = stamp_projection owners stamp_list (project owners ctx)'
    at=source.rindex(stamp)
    source=source[:at]+'''    val _=if !test_identity_stamp_cut then
      Codec.comparison_budget:=SOME(ref 200000000)
      else ()
'''+source[at:]
    helper='''    fun test_identity_seal (Meter {work,...}) = let
      val Work {index,expansion,expansion_limit,...}= !work
    in work:=Work {index=index,expansion=expansion,
      index_limit= !index,expansion_limit=expansion_limit} end
    fun test_identity_bound_work
        (Work {index,expansion,index_limit,expansion_limit}) =
      Work {index=index,expansion=expansion,expansion_limit=expansion_limit,
        index_limit=case !test_identity_work_limit of NONE=>index_limit
          | SOME n=>IntInf.min(index_limit,IntInf.fromInt n)}
'''
    replace('    fun new_meter () = let val work = ref (new_work limit)',
            helper+'    fun new_meter () = let val work =\n'
            '      ref (test_identity_bound_work (new_work limit))')
    replace('work=ref (new_work limit),aggregate=aggregate,',
            'work=ref (test_identity_bound_work (new_work limit)),\n'
            '       aggregate=aggregate,')
    return source
