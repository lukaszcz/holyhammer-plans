from pathlib import Path
p=Path('src/holyhammer/delta-codec-test/checked-identity-inject.py')
s=p.read_text()
s=s.replace("    replace('            val values=canonical_ranks meter arena view',\n            '            val _=(!test_identity_probe) \"ranks-before\"\\n            val values=canonical_ranks meter arena view\\n            val _=(!test_identity_probe) \"ranks-derived\"')", "    replace('            val values=case packed of NONE=>canonical_ranks meter arena view',\n            '            val _=(!test_identity_probe) \"ranks-before\"\\n            val values=case packed of NONE=>canonical_ranks meter arena view')\n    replace('          in Thread_Attributes.with_attributes\\n            Thread_Attributes.no_interrupts (fn _=>\\n              (ranks:=SOME values;',\n            '            val _=(!test_identity_probe) \"ranks-derived\"\\n          in Thread_Attributes.with_attributes\\n            Thread_Attributes.no_interrupts (fn _=>\\n              (ranks:=SOME values;')")
s=s.replace("    old='''payload=payload,meter=meter,compact=compact} end)) ()'''\n    assert body.count(old)==1\n    body=body.replace(old,\n        'payload=payload,meter=meter,compact=compact} end))) ()',1)","    old='''packed_fact_copy=if Option.isSome packed then fact_charge else 0} end)) ()'''\n    assert body.count(old)==1\n    body=body.replace(old,\n        'packed_fact_copy=if Option.isSome packed then fact_charge else 0} end))) ()',1)")
s=s.replace("old='''            (Option.app", "old='''            (#close builder ();\n             Option.app")
s=s.replace("body=body.replace(old,'''            ((case compact", "body=body.replace(old,'''            (#close builder ();\n             (case compact")
s=s.replace('checked_identity_owner meter ctx (#current proofs)\n          (V2Syntax.checked_ranks mode) arena view','checked_identity_owner ctx (#current proofs)\n          (V2Syntax.checked_ranks mode) packed arena view')
s=s.replace('Array.update(facts,i,SOME fact)', 'Array.update(values,i,SOME fact)')
s=s.replace('''              val owned=(if !test_identity_view_refunded then 0 else
                #storage_fee view)+8192+
                V2Syntax.checked_text_charge arena+
                V2Syntax.checked_rank_charge arena+ !row_owned''','''              val V2Syntax.CheckedTextMode {charge,...}=mode
              val owned=(if !test_identity_view_refunded then 0 else
                #storage_fee view)+ !charge+ !row_owned''')
anchor="    replace('''            (storage:=NONE;release meter (128+16*node_count+16*cache_count)))''',"
addition='''    replace('''+'\'\'\''+'''        fun validate (true,i)= #validate_document view i
          | validate(false,i)= #validate_binding view i'''+"'''"+''',
            '''+"'''"+'''        fun checked action=let
          val _=(!test_identity_probe) "emit"
          val _=if !test_identity_fill_output then
            (case meter of Meter {output,...}=>output:=2147483647) else ()
          val _=action()
          val _=(!test_identity_probe) "emitted"
        in () end
        fun validate (true,i)=checked(fn()=> #validate_document view i)
          | validate(false,i)=checked(fn()=> #validate_binding view i)'''+"'''"+''')
    replace('''+"'''"+'''(fn(key,text)=>packed_compare_text_from lookup keys(index key,text))'''+"'''"+''',
            '''+"'''"+'''(fn(key,text)=>((!test_identity_probe) "compare";
          packed_compare_text_from lookup keys(index key,text)))'''+"'''"+''')
'''
assert anchor in s
s=s.replace(anchor,addition+anchor)
p.write_text(s)
