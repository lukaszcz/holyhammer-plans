"""Private compact-owner controls for the existing codec selftest harness."""

def inject(source):
    def replace(old, new):
        nonlocal source
        assert source.count(old) == 1, (old, source.count(old))
        source = source.replace(old, new, 1)

    globals = '''val test_identity_room = ref (NONE : int option)
val test_identity_work_limit = ref (NONE : int option)
val test_identity_rank_cut = ref 0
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
    globals += 'val test_packed_enabled = ref true\n'
    replace('val test_compact_enabled = ref false\n',
            'val test_compact_enabled = ref false\n' + globals)
    replace('''    fun packed_text (keys:packed_keys) i =
      packed_render (packed_length keys i) (packed_cursor keys i)''',
            '''    fun packed_text (keys:packed_keys) i =
      ((!test_identity_probe) "packed-text";
       packed_render (packed_length keys i) (packed_cursor keys i))''')
    replace('(owned:=false;release meter 1024)',
            '(owned:=false;release meter 1024;'
            '(!test_identity_probe) "controller-refunded")')
    replace('val use_packed=compact_allowed andalso',
            'val use_packed=compact_allowed andalso !test_packed_enabled andalso')
    replace('              (#enable builder ();',
            '              (#enable builder ();\n               (!test_identity_probe) "packed-enabled";')
    replace('            fun word n = let',
            '            fun word n = let\n              val _=(!test_identity_probe) "packed-word"')
    replace('              val value=copy ()',
            '              val _=(!test_identity_probe) "packed-copy-before"\n              val value=copy ()\n              val _=(!test_identity_probe) "packed-copy-after"')
    replace('        val values=copied ()',
            '        val _=(!test_identity_probe) "packed-directory-before"\n        val values=copied ()\n        val _=(!test_identity_probe) "packed-directory-after"')
    replace('      val values=copy ()',
            '      val _=(!test_identity_probe) "packed-facts-before"\n      val values=copy ()\n      val _=(!test_identity_probe) "packed-facts-after"')
    replace('            val _=Option.app (fn {quota,...}=>quota(!scratch,!peak))',
            '            val _=(!test_identity_probe) "packed-quota-before"\n            val _=Option.app (fn {quota,...}=>quota(!scratch,!peak))')
    replace('          in owner_seal:=NONE end)',
            '          in owner_seal:=NONE;\n             (!test_identity_probe) "packed-quota-after" end)')
    replace('''        val available=IntInf.fromInt(scratch_limit- !scratch)
      in preparing<=available''',
            '''        val available=IntInf.fromInt(case !test_identity_room of
            NONE=>scratch_limit- !scratch
          | SOME cap=>Int.min(cap,scratch_limit- !scratch))
      in preparing<=available''')
    replace('      (fn(key,text)=>codec_string_compare(value key,text))',
            '''      (fn(key,text)=>((!test_identity_probe) "compare";
        codec_string_compare(value key,text)))''')
    replace('      (fn key=>ignore(value key)) end',
            '''      (fn key=>let
        val _=(!test_identity_probe) "emit"
        val _=if !test_identity_fill_output then
          (case meter of Meter {output,...}=>output:=2147483647) else ()
        val _=ignore(value key)
        val _=(!test_identity_probe) "emitted"
      in () end) end''')
    replace('''        fun validate (true,i)= #validate_document view i
          | validate(false,i)= #validate_binding view i''',
            '''        fun checked action=let
          val _=(!test_identity_probe) "emit"
          val _=if !test_identity_fill_output then
            (case meter of Meter {output,...}=>output:=2147483647) else ()
          val _=action()
          val _=(!test_identity_probe) "emitted"
        in () end
        fun validate (true,i)=checked(fn()=> #validate_document view i)
          | validate(false,i)=checked(fn()=> #validate_binding view i)''')
    replace('''(fn(key,text)=>packed_compare_text_from lookup keys(index key,text))''',
            '''(fn(key,text)=>((!test_identity_probe) "compare";
          packed_compare_text_from lookup keys(index key,text)))''')
    replace('''            (storage:=NONE;release meter (128+16*node_count+16*cache_count)))''',
            '''            (storage:=NONE;
             (!test_identity_probe) "materializer-cleared";
             release meter (128+16*node_count+16*cache_count);
             test_identity_view_refunded:=true))''')
    replace('''      compare=fn(i,j)=>((!codec_compare_steps) ();
        Int.compare(Vector.sub(ranks,i),Vector.sub(ranks,j))),''',
            '''      compare=fn(i,j)=>((!test_identity_probe) "compare";
        (!codec_compare_steps) ();
        Int.compare(Vector.sub(ranks,i),Vector.sub(ranks,j))),''')
    replace('''      val row_owned=ref 0''',
            '''      val row_owned=ref 0
      val test_materializer_closed=ref false
      val _=test_identity_view_refunded:=false''')
    replace('''      val _=Option.app (fn _=> #close view ()) compact''',
            '''      val _=Option.app (fn _=>
        (#close view ();test_materializer_closed:=true;
         (!test_identity_probe) "materializer-closed")) compact''')
    replace('(release meter (!charge);charge:=0;owned:=false))',
            '(release meter (!charge);charge:=0;owned:=false;'
            '(!test_identity_probe) "factory-refunded"))')
    replace('            val values=case packed of NONE=>canonical_ranks meter arena view',
            '            val _=(!test_identity_probe) "ranks-before"\n            val values=case packed of NONE=>canonical_ranks meter arena view')
    replace('          in Thread_Attributes.with_attributes\n            Thread_Attributes.no_interrupts (fn _=>\n              (ranks:=SOME values;',
            '            val _=(!test_identity_probe) "ranks-derived"\n          in Thread_Attributes.with_attributes\n            Thread_Attributes.no_interrupts (fn _=>\n              (ranks:=SOME values;')
    replace('               charge:= !charge-sorting_charge)) end) compact',
            '               charge:= !charge-sorting_charge;\n               (!test_identity_probe) "ranks-refunded")) end) compact')
    replace('      fun tick ()=step meter ()',
            '      fun tick ()=((!test_identity_probe) "rank-step";\n'
            '        step meter ())')
    replace('            val _=(!test_identity_probe) "ranks-before"',
            '            val _=(!test_identity_probe) "ranks-before"\n            val _=case !test_identity_rank_cut of\n                1=>test_identity_seal meter\n              | 2=>comparison_budget:=SOME(ref 200000000)\n              | 3=>(case !scan_budget of NONE=>raise Fail "missing scan"\n                  | SOME {used,limit,...}=>limit:= !used)\n              | _=>()')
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
    old='''packed_fact_copy=if Option.isSome packed then fact_charge else 0}
        end)) ()'''
    assert body.count(old)==1
    body=body.replace(old,
        'packed_fact_copy=if Option.isSome packed then fact_charge else 0}\n'
        '        end))) ()',1)
    old='''            (ignore(Exn.capture (#close builder) ());
             Option.app (fn mode=>
               ignore(Exn.capture (close_checked meter) mode)) compact;
             ignore(Exn.capture (#close view) ());
             Exn.reraise error)'''
    assert body.count(old)==1
    body=body.replace(old,'''            (ignore(Exn.capture (#close builder) ());
             (case compact of NONE=>ignore(Exn.capture (#close view) ())
              | SOME mode=>let
                  val Meter {scratch,...}=meter
                  val held_before= !scratch
                  val CheckedTextMode {charge,...}=mode
                  val owned= !charge+ #storage_fee view
                  val _=ignore(Exn.capture (close_checked meter) mode)
                  val _=ignore(Exn.capture (#close view) ())
                in test_identity_cleanups:=
                  (held_before,owned,!scratch):: !test_identity_cleanups end);
             Exn.reraise error)''',1)
    source=prefix+body+suffix
    replace('''      val compact_owner=Option.map
        (fn mode=>checked_identity_owner ctx (#current proofs)
          (V2Syntax.checked_ranks mode) packed arena view)
        compact''',
            '''      val compact_owner=Option.map
        (fn mode=>checked_identity_owner ctx (#current proofs)
          (V2Syntax.checked_ranks mode) packed arena view)
        compact
      val _=if is_compact andalso !test_identity_owner_cut then
        V2Syntax.test_identity_seal meter else ()
      val _=if is_compact then (!test_identity_probe) "owner" else ()''')
    replace('''    in Array.update(values,i,SOME fact) end''',
            '''    in Array.update(values,i,SOME fact);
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
    replace('''              val _=ignore(Exn.capture (#close view) ())
              val _=ignore(Exn.capture (V2Syntax.close_checked meter) mode)''',
            '''              val V2Syntax.Meter {scratch,...}=meter
              val held_before= !scratch
              val V2Syntax.CheckedTextMode {charge,...}=mode
              val owned=(if !test_identity_view_refunded then 0 else
                #storage_fee view)+ !charge+ !row_owned
              val _=ignore(Exn.capture (#close view) ())
              val _=ignore(Exn.capture (V2Syntax.close_checked meter) mode)''')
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
