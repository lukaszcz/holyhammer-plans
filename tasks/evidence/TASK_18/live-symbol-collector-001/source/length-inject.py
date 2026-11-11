"""Fixture-only old oracle and event ledger; no production controls."""
from pathlib import Path


def inject(source, reference, planner_reference, ecb_reference):
    oracle = Path(reference).read_text()
    assert oracle.count('    fun materializer meter') == 1
    oracle = oracle.replace('    fun materializer meter',
                            '    fun test_original_materializer meter', 1)
    # The unchanged renderer oracle has no compact lifetime API. Supply only
    # private non-rendering fields needed by the enlarged record type.
    oracle = oracle.replace('release_nodes=release_nodes}:materialized end',
        'release_nodes=release_nodes,validate_goal=fn _=>raise Fail "oracle",'
        'validate_binding=fn _=>raise Fail "oracle",'
        'validate_document=fn _=>raise Fail "oracle",close=fn()=>(),'
        'storage_fee=0,planning_peak=fn()=>0,node_peak=fn()=>0}'
        ':materialized end')
    # Preserve the frozen renderer/walker oracle for its original all-node
    # operation. The new type-only collector is compared with a filtered
    # all-node oracle separately; it has no invented oracle implementation.
    assert oracle.count('nodes=graph_nodes,') == 1
    oracle = oracle.replace('nodes=graph_nodes,',
        'nodes=fn all=>if all then graph_nodes else raise Fail "oracle types",')
    prior = Path(planner_reference).read_text()
    assert prior.count('    fun materializer meter') == 1
    prior = prior.replace('    fun materializer meter',
                          '    fun test_planned_materializer meter', 1)
    ecb = Path(ecb_reference).read_text()
    assert ecb.count('    fun materializer meter') == 1
    ecb = ecb.replace('    fun materializer meter',
                      '    fun test_ecb_materializer meter', 1)
    # Adapt only legacy node collection in the frozen renderer factories.
    # Their unimplemented live selection fails explicitly if ever requested.
    import re
    def legacy_collection(text):
        pattern = r'(?<![A-Za-z0-9_])nodes=(.*?),\s*release_nodes=release_nodes,'
        def field(match):
            return ('collect_nodes=fn selected=>fn all=>fn i=>'
                    'if selected then raise Fail "oracle live symbols" else '
                    'let val get=(' + match[1] + ') '
                    'val ids=get all i in(ids,64*length ids)end,')
        result, count = re.subn(pattern, field, text, flags=re.S)
        assert count == 1
        return result
    oracle, prior, ecb = map(legacy_collection, (oracle, prior, ecb))
    anchor = '    fun vector_list values ='
    assert source.count(anchor) == 1
    source = source.replace(anchor,
        "    datatype field = Atom of int | Number of int\n" +
        oracle + prior + ecb + anchor)

    def replace(old, new, count=1):
        nonlocal source
        assert source.count(old) == count, (old, source.count(old))
        source = source.replace(old, new)

    replace('    val scratch_limit = 33554432',
            '    val test_length_event = ref\n'
            '      (fn (_ : string * IntInf.int) => ())\n'
            '    val test_length_output_limit = ref (NONE : int option)\n'
            '    val scratch_limit = 33554432')
    replace('       else total := !total+1\n'
            '    in if !test_exact_index_step_remaining=1 then',
            '       else total := !total+1\n'
            '      val _ = (!test_length_event) ("step",1)\n'
            '    in if !test_exact_index_step_remaining=1 then')
    replace('    fun reserve (Meter {scratch,peak,evictions,...})'
            ' amount = let',
            '    fun reserve (Meter {scratch,peak,evictions,...})'
            ' amount = let\n'
            '      val _ = (!test_length_event)\n'
            '        ("reserve",IntInf.fromInt amount)')
    old = '''    fun release (Meter {scratch,...}) amount =
      if amount >= 0 andalso amount <= !scratch then
        scratch := !scratch-amount
      else raise CodecFailure (Internal "v2 scratch release")'''
    new = '''    fun release (Meter {scratch,...}) amount = let
      val _ = (!test_length_event) ("release",IntInf.fromInt amount)
    in if amount >= 0 andalso amount <= !scratch then
        scratch := !scratch-amount
      else raise CodecFailure (Internal "v2 scratch release") end'''
    replace(old, new)
    old = '''    fun output (Meter {output,...}) amount =
      if amount < 0 orelse amount > 2147483647 - !output then
        raise CodecFailure (Resource "expanded bytes")
      else (output := !output+amount; spend_bytes amount)'''
    new = '''    fun output (Meter {output,...}) amount = let
      val _ = (!test_length_event) ("output",IntInf.fromInt amount)
    in if amount < 0 orelse amount > 2147483647 - !output then
        raise CodecFailure (Resource "expanded bytes")
      else (output := !output+amount; spend_bytes amount) end'''
    replace(old, new)
    replace('      val output_limit = #output captured_identity_limits',
            '      val output_limit = case !test_length_output_limit of\n'
            '          NONE => #output captured_identity_limits\n'
            '        | SOME n => n', 4)
    old = '''      fun output_size amount =
        if amount >= 0 andalso amount <= IntInf.fromInt output_limit then
          IntInf.toInt amount
        else raise CodecFailure (Resource "v2 canonical output")'''
    new = '''      fun output_size amount = let
        val _ = (!test_length_event) ("size",IntInf.min(amount,
          IntInf.fromInt output_limit+1))
      in if amount >= 0 andalso amount <= IntInf.fromInt output_limit then
          IntInf.toInt amount
        else raise CodecFailure (Resource "v2 canonical output") end'''
    replace(old, new, 4)
    # Failed sizes are not a public result. Normalize only rejected amounts
    # so saturated native arithmetic and the exact frozen oracle expose the
    # same failure boundary; all successful size events remain exact.
    old = '''      fun goal_output_size amount =
        if amount>=0 andalso amount<=output_limit then amount
        else raise CodecFailure (Resource "v2 canonical output")'''
    new = '''      fun goal_output_size amount = let
        val _ = (!test_length_event) ("size",IntInf.min(
          IntInf.fromInt amount,IntInf.fromInt output_limit+1))
      in if amount>=0 andalso amount<=output_limit then amount
        else raise CodecFailure (Resource "v2 canonical output") end'''
    replace(old, new)
    replace('      fun decimal n = (step meter (); Int.toString n)',
            '      fun decimal n =\n'
            '        ((!test_length_event) ("decimal",IntInf.fromInt n);\n'
            '         step meter (); Int.toString n)')
    replace('      fun decimal n = (step meter (); decimal_text n)',
            '      fun decimal n =\n'
            '        ((!test_length_event) ("decimal",IntInf.fromInt n);\n'
            '         step meter (); decimal_text n)', 3)
    replace('        fun number n = (step meter (); unsigned_digits n)',
            '        fun number n =\n'
            '          ((!test_length_event) ("decimal",IntInf.fromInt n);\n'
            '           step meter (); unsigned_digits n)', 3)
    replace('        val generation = !epoch\n',
            '        val generation = !epoch\n'
            '        val _ = (!test_length_event)\n'
            '          ("epoch",IntInf.fromInt generation)\n', 9)
    replace('          | field_size (Number n) = '
            '(step meter (); decimal_width n)',
            '          | field_size (Number n) =\n'
            '              ((!test_length_event) '
            '("decimal",IntInf.fromInt n);\n'
            '               step meter (); decimal_width n)')
    return source
