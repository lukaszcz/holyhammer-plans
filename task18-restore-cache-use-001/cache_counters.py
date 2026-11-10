"""Source-only plain-ref cache observers; no per-operation logger or lock."""
NAMES = ['symbols_proposed', 'symbols_namespace', 'symbols_admitted',
         'symbols_cleared', 'symbols_evicted', 'arity_admitted',
         'arity_hits', 'arity_misses', 'arity_standard_eligible',
         'arity_evicted', 'scope_admitted', 'scope_capacity',
         'scope_queries', 'scope_hits', 'scope_misses', 'scope_collisions',
         'scope_published', 'scope_cap_fallback', 'scope_standard_eligible',
         'scope_evicted', 'symbols_storage_denied',
         'symbols_registration_denied', 'arity_denied', 'scope_denied']


def instrument_cache_usage(text):
    def replace(old, new):
        nonlocal text
        assert text.count(old) == 1, (old, text.count(old))
        text = text.replace(old, new)

    def bump(name):
        return 'cache_use_' + name + ':= !cache_use_' + name + '+1'

    declarations = ''.join('  val cache_use_' + n + ' = ref 0\n'
                           for n in NAMES)
    declarations += '  fun diagnostic_reset_cache_counts () = (\n' + \
        ';\n'.join('    cache_use_' + n + ':=0' for n in NAMES) + ')\n'
    declarations += '  fun diagnostic_cache_counts () = [\n' + \
        ',\n'.join('    ("' + n + '",!cache_use_' + n + ')'
                    for n in NAMES) + ']\n'
    replace('  type closed_scope_data =', declarations +
            '  type closed_scope_data =')
    replace('val proposed = if Option.isSome namespace then count else 0',
            'val proposed = if Option.isSome namespace then count else 0\n'
            '      val _=cache_use_symbols_proposed:=\n'
            '        !cache_use_symbols_proposed+proposed\n'
            '      val _=if Option.isSome namespace then ' +
            bump('symbols_namespace') + ' else ()')
    replace('''      fun clear_symbols () =
        (clear_closed_scopes();close_arities();''',
            '''      fun clear_symbols () =
        ((case !symbols of NoSymbols=>() | _=>''' +
            bump('symbols_cleared') + ''');
         clear_closed_scopes();close_arities();''')
    replace('val cell = ref (SOME clear_symbols)',
            'val cell = ref (SOME (fn()=>\n'
            '              ((case !symbols of NoSymbols=>() | _=>\n'
            '                (' + bump('symbols_evicted') + ';\n'
            '               (case !arity_proofs of NONE=>() | SOME _=>' +
            bump('arity_evicted') + ');\n'
            '               (case !closed_scopes of NONE=>() | SOME _=>' +
            bump('scope_evicted') + ');\n'
            '               ()));clear_symbols())))')
    replace('''              (Array.array(proposed,NONE : symbol_certificate option))
            val _ = symbol_registration := SOME cell''',
            '''              (Array.array(proposed,NONE : symbol_certificate option))
            val _ = ''' + bump('symbols_admitted') + '''
            val _ = symbol_registration := SOME cell''')
    replace('''    in SOME {peek=peek,remember=remember,retire=retire,charge=amount}
      :arity_proof_owner option''',
            '''    in (''' + bump('arity_admitted') + ''';
      SOME {peek=peek,remember=remember,retire=retire,charge=amount}
      :arity_proof_owner option)''')
    replace('''              val cached=standard_arity_hooks () andalso
                cached_arity_proof arity_proofs i=descriptor_id
            in if cached then () else let''',
            '''              val hooks=standard_arity_hooks()
              val _=if hooks then ''' + bump('arity_standard_eligible') + '''
                else ()
              val cached=hooks andalso
                cached_arity_proof arity_proofs i=descriptor_id
              val _=if cached then ''' + bump('arity_hits') + '''
                else ''' + bump('arity_misses') + '''
            in if cached then () else let''')
    replace('''height=ref 0,charge=amount})))()''',
            '''height=ref 0,charge=amount};
              ''' + bump('scope_admitted') + ''';
              cache_use_scope_capacity:=
                Int.max(!cache_use_scope_capacity,capacity))))()''')
    replace('''    val summarized = case layout of ScopedPrecheckedLayout (_,slot) =>
        if standard_type_hooks () then !slot else NONE''',
            '''    val summarized = case layout of ScopedPrecheckedLayout (_,slot) =>
        let val hooks=standard_type_hooks()
            val _=if hooks then ''' + bump('scope_standard_eligible') + '''
              else ()
        in if hooks then !slot else NONE end''')
    replace('''          val id=node_id t
        in case Array.sub(slots,id mod Array.length slots) of''',
            '''          val id=node_id t
          val _=''' + bump('scope_queries') + '''
        in case Array.sub(slots,id mod Array.length slots) of''')
    replace('''            SOME(saved,n,h)=>if saved<>id then miss depth env t''',
            '''            SOME(saved,n,h)=>if saved<>id then
                (''' + bump('scope_collisions') + ''';
                 ''' + bump('scope_misses') + ''';miss depth env t)''')
    replace('''(work:= !work+n-1;loose:=0;nodes:=n;height:=h)''',
            '(' + bump('scope_hits') + ''';
                 work:= !work+n-1;loose:=0;nodes:=n;height:=h)''')
    replace('''              else frontier depth env t
          | NONE=>miss depth env t''',
            '''              else (''' + bump('scope_cap_fallback') + ''';
                frontier depth env t)
          | NONE=>(''' + bump('scope_misses') + ''';miss depth env t)''')
    replace('''| NONE=>Array.update(slots,at,SOME(id,!nodes,!height)) end''',
            '| NONE=>(' + bump('scope_published') + ''';
              Array.update(slots,at,SOME(id,!nodes,!height))) end''')
    replace('''      val _ = if proposed=0 orelse
        not (V2Syntax.optional_cells meter (proposed+4) 8) then () else let''',
            '''      val _ = if proposed=0 then () else
        if not (V2Syntax.optional_cells meter (proposed+4) 8) then
          (''' + bump('symbols_storage_denied') + ''') else let''')
    replace('''          else clear_symbols () end
      (* Reuse the existing optional owner's registration and lifetime. *)''',
            '''          else (''' + bump('symbols_registration_denied') + ''';
            clear_symbols ()) end
      (* Reuse the existing optional owner's registration and lifetime. *)''')
    replace('''  in if not fits orelse
      not(V2Syntax.optional_cells meter (amount-32) 1) then NONE
    else ((let''',
            '''  in if not fits then NONE else
      if not(V2Syntax.optional_cells meter (amount-32) 1) then
        (''' + bump('arity_denied') + ''';NONE)
    else ((let''')
    replace('''            if capacity<=0 orelse
              not(optional_cells meter (amount-32) 1) then ()''',
            '''            if capacity<=0 then () else
              if not(optional_cells meter (amount-32) 1) then
                (''' + bump('scope_denied') + ''')''')
    assert text.endswith('end\n')
    text = text[:-4] + '''fun diagnostic_reset_cache_counts () =
  Codec.diagnostic_reset_cache_counts ()
fun diagnostic_cache_counts () = Codec.diagnostic_cache_counts ()
end
'''
    return text


def instrument_public_load(text):
    old = '''fun hh_learning_load request =
  hhRestoreCoarse.run "public-restore" (fn()=>coarse_hh_learning_load request)'''
    new = '''fun hh_learning_load request =
  (hhLearnDelta.diagnostic_reset_cache_counts();
   hhRestoreCoarse.run "public-restore" (fn()=>coarse_hh_learning_load request))'''
    assert text.count(old) == 1
    return text.replace(old, new)
