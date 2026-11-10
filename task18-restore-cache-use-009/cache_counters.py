"""Source-only plain-ref cache observers; no per-operation logger or lock."""
NAMES = ['symbols_proposed', 'symbols_namespace', 'symbols_admitted',
         'symbols_cleared', 'symbols_evicted', 'arity_admitted',
         'arity_hits', 'arity_misses', 'arity_standard_eligible',
         'arity_evicted', 'scope_admitted', 'scope_capacity',
         'scope_queries', 'scope_hits', 'scope_misses', 'scope_collisions',
         'scope_published', 'scope_cap_fallback', 'scope_standard_eligible',
         'scope_evicted', 'symbols_storage_denied',
         'symbols_registration_denied', 'arity_denied', 'scope_denied',
         'scope_logical_nodes_reused', 'count_logical_numeric_updates',
         'count_hinted_hits', 'count_hinted_misses', 'count_core_tree',
         'count_core_buckets', 'count_core_fixed', 'count_core_uniform',
         'freq_freeze_flat_rows', 'freq_freeze_flat_cells',
         'freq_freeze_tree_rows', 'freq_freeze_tree_cells',
         'count_direct_uncached', 'scope_dense_admitted',
         'scope_sparse_admitted', 'scope_dense_denied']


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
    replace('''    val summarized = case layout of ScopedPrecheckedLayout (_,slot) =>
        if standard_type_hooks () then scope_results slot else NONE''',
            '''    val summarized = case layout of ScopedPrecheckedLayout (_,slot) =>
        let val hooks=standard_type_hooks()
            val _=if hooks then ''' + bump('scope_standard_eligible') + '''
              else ()
        in if hooks then scope_results slot else NONE end''')
    replace('''          val status=lookup id
        in if status=1 then''',
            '''          val status=lookup id
          val _=''' + bump('scope_queries') + '''
          val _=if status=1 then () else ''' + bump('scope_misses') + '''
          val _=if status=2 then ''' + bump('scope_collisions') + ''' else ()
        in if status=1 then''')
    replace('''(work:= !work+n-1;loose:=0)''',
            '(' + bump('scope_hits') + ''';
               cache_use_scope_logical_nodes_reused:=
                 !cache_use_scope_logical_nodes_reused+n-1;
               work:= !work+n-1;loose:=0)''')
    replace('''            else frontier depth env t
          end
          else miss depth env t''',
            '''            else (''' + bump('scope_cap_fallback') + ''';
              frontier depth env t)
          end
          else miss depth env t''')
    replace('                 Array.update(counts,at,!nodes)) end',
            '                 Array.update(counts,at,!nodes);\n'
            '                 ' + bump('scope_published') + ') end')
    replace('                 Array.update(counts,id,!nodes))',
            '                 Array.update(counts,id,!nodes);\n                 ' + bump('scope_published') + ')')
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
    replace('        val dense=if not dense_fits then false else\n          allocate (2080+16*count)\n            (fn()=>DenseScopes(Array.array(count,0),Array.array(count,0)))',
            '        val dense=if not dense_fits then false else let\n          val admitted=allocate (2080+16*count)\n            (fn()=>DenseScopes(Array.array(count,0),Array.array(count,0)))\n          val _=if admitted then (' + bump('scope_admitted') + ';' +
            bump('scope_dense_admitted') + ';\n            cache_use_scope_capacity:=\n              Int.max(!cache_use_scope_capacity,count))\n            else ' + bump('scope_dense_denied') + '\n        in admitted end')
    replace('      in if dense orelse slots<=0 then () else\n'
            '          ignore(allocate (2080+96*capacity)\n'
            '            (fn()=>SparseScopes(Array.array(slots,0),'
            'Array.array(slots,0),\n'
            '              Array.array(slots,0)))) end',
            '      in if dense orelse slots<=0 then () else let\n'
            '          val admitted=allocate (2080+96*capacity)\n'
            '            (fn()=>SparseScopes(Array.array(slots,0),'
            'Array.array(slots,0),\n'
            '              Array.array(slots,0)))\n'
            '          val _=if admitted then (' + bump('scope_admitted') +
            ';' + bump('scope_sparse_admitted') + ';\n'
            '            cache_use_scope_capacity:=\n'
            '              Int.max(!cache_use_scope_capacity,slots))\n'
            '            else ' + bump('scope_denied') + '\n'
            '        in () end end')
    start = text.index('  fun increment_count_features meter prior_total cells fs = let')
    stop = text.index('  (* Two arrays plus live SOME cells:', start)
    body = text[start:stop]
    old = '      val _ = (!codec_restore_step) 50'
    assert body.count(old) == 1
    body = body.replace(old, old + '\n      val _=' +
                        bump('count_logical_numeric_updates'))
    old = 'List.app (fn _ => (!codec_restore_step) 50) fs'
    assert body.count(old) == 1
    body = body.replace(old, 'List.app (fn _ => ((!codec_restore_step) 50; ' +
                        bump('count_logical_numeric_updates') + ')) fs')
    text = text[:start] + body + text[stop:]
    start = text.index('  fun increment_cached_features reclaim (pool:count_hint_pool)')
    stop = text.index('  fun ordered_numeric_counter counter =', start)
    body = text[start:stop]
    old = '        val _ = (!codec_restore_step) 50'
    assert body.count(old) == 1
    body = body.replace(old, old + '\n        val _=' +
                        bump('count_logical_numeric_updates'))
    old = 'List.app (fn _=>(!codec_restore_step) 50) fs'
    assert body.count(old) == 1
    body = body.replace(old, 'List.app (fn _=>((!codec_restore_step) 50; ' +
                        bump('count_logical_numeric_updates') + ')) fs')
    old = 'if increment_hint counter i f then () else let'
    assert body.count(old) == 1
    body = body.replace(old, 'if increment_hint counter i f then (' +
                        bump('count_hinted_hits') + ') else let\n' +
                        '          val _=' + bump('count_hinted_misses'))
    old = '          | _ => ignore(increment_numeric_cell reclaim\n              (SOME meter) counter f)'
    assert body.count(old) == 1
    body = body.replace(old, '          | _ => (' + bump('count_direct_uncached') +
                        ';\n              ignore(increment_numeric_cell reclaim\n                (SOME meter) counter f))')
    text = text[:start] + body + text[stop:]
    start = text.index('  fun ordered_numeric_counter counter =')
    stop = text.index('  (* The existing ordered pair list', start)
    body = text[start:stop]
    for kind, label in [('Uniform', 'uniform'), ('Tree', 'tree'),
                        ('Fixed', 'fixed')]:
        if kind == 'Uniform':
            old = 'NumericUniform {features,total} => map (fn f => (f,!total)) features'
            new = 'NumericUniform {features,total} => (' + bump('count_core_uniform') +                   '; map (fn f => (f,!total)) features)'
        else:
            old = 'Numeric' + kind + ' table => map (fn (f,n) => (f,!n)) (dlist table)'
            new = 'Numeric' + kind + ' table => (' + bump('count_core_' + label) +                   '; map (fn (f,n) => (f,!n)) (dlist table))'
        assert body.count(old) == 1
        body = body.replace(old, new)
    old = 'NumericBuckets {buckets,heads,heap,...} => let'
    assert body.count(old) == 1
    body = body.replace(old, old + '\n        val _=' + bump('count_core_buckets'))
    text = text[:start] + body + text[stop:]
    replace('''      CountTree(Redblackmap.fromOrderedList Int.compare entries)
    else let''',
            '''      (''' + bump('freq_freeze_tree_rows') + ''';
       cache_use_freq_freeze_tree_cells:= !cache_use_freq_freeze_tree_cells+size;
       CountTree(Redblackmap.fromOrderedList Int.compare entries))
    else let''')
    replace('''    in CountFlat{keys=keys,values=values,patch=dempty Int.compare} end''',
            '''    in (''' + bump('freq_freeze_flat_rows') + ''';
      cache_use_freq_freeze_flat_cells:= !cache_use_freq_freeze_flat_cells+size;
      CountFlat{keys=keys,values=values,patch=dempty Int.compare}) end''')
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
