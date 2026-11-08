from pathlib import Path
p = Path('src/holyhammer/hhLearnDelta.sml')
s = p.read_text()
a = s.index('  fun goal_with_live live arities fuel descriptors active s = let\n')
b = s.index('  fun goal arities fuel descriptors active s =\n', a)
old = s[a:b]
Path('.agent-files/structured-codec-001/goal-with-live.original.sml').write_text(old)
body = old.split(' = let\n', 1)[1]
parse_start = body.index('    val root_wire = ')
parse_end = body.index('    val recipes = ', parse_start)
parse = body[parse_start:parse_end]
body = body[:parse_start] + body[parse_end:]
node_start = body.index('    fun node (wire, i) = let\n')
node_end = body.index('    val _ = foldl node 0 nodes\n', node_start)
node = body[node_start:node_end]
node = node.replace('    fun node (wire, i) = let\n'
    '      val parts = map span_text (span_frames wire)\n',
    '    fun node (wire, i) =\n'
    '      define (map span_text (span_frames wire),#len wire,i)\n'
    '    and define (parts,wire_bytes,i) = let\n')
node = node.replace('if active then', 'if eager then')
node = node.replace('SOME (#len wire,refs)', 'SOME (wire_bytes,refs)')
body = body[:node_start] + node + body[node_end:]
body = body.replace('    val _ = foldl node 0 nodes\n', '')
scope_start = body.index('    val work = ref 0\n')
scope_end = body.index('    fun chain EQUAL f = f ()', scope_start)
scope = body[scope_start:scope_end]
scope = scope.replace('    val _ = app root hyps\n'
    '    val _ = root result\n', '')
scope = ('    fun scope_roots (hyps,result) = let\n' + scope +
    '    in app root hyps; root result end\n')
body = body[:scope_start] + scope + body[scope_end:]
ordered_start = body.index('    val _ = if ordered termcmp (map tm hyps)')
ordered_end = body.index('    val seen = ', ordered_start)
ordered = body[ordered_start:ordered_end]
ordered = ordered.replace('    val _ = if ordered',
    '    fun ordered_roots hyps = if ordered')
body = body[:ordered_start] + ordered + body[ordered_end:]
canon_start = body.index('    val seen = ')
canon_end = body.index('    (* Unique exact recipes', canon_start)
canon = body[canon_start:canon_end]
canon = ('    fun canonical_roots (hyps,result) = let\n' + canon +
    '    in () end\n')
body = body[:canon_start] + canon
activation = '''    fun activate i = case get (Int.toString i) of
        Ty (t as V _,_) => validate_type i t
      | Ty (t as T (_,thy,name,args,_),_) =>
          (case Type.op_arity {Thy=thy,Tyop=name} of
             SOME n => if n=length args then () else raise Fail "type arity"
           | NONE => raise Fail "missing type";
           validate_type i t)
      | Tm (Const (_,thy,name,t)) => validate_constant thy name t
      | Tm _ => ()
'''
body = body.replace('    fun scope_roots (hyps,result) = let\n',
    activation + '    fun scope_roots (hyps,result) = let\n')
# Reserve new native values only for the v2 caller. V1 supplies a no-op.
body = body.replace('      val entry = case live of NONE => NONE',
    '      val _ = reserve_native amount\n'
    '      val entry = case live of NONE => NONE')
engine = ('  fun new_recipe_graph live arities fuel descriptors\n'
    '      active eager count reserve_native = let\n' + body +
    '  in {node=node,define=define,activate=activate,scope=scope_roots,\n'
    '      ordered=ordered_roots,canonical=canonical_roots} end\n')
wrapper = '''  fun goal_with_live live arities fuel descriptors active s = let
''' + parse + '''    val graph = new_recipe_graph live arities fuel descriptors
      active active count (fn _ => ())
    val _ = foldl (#node graph) 0 nodes
    val _ = (#scope graph) (hyps,result)
    val _ = (#ordered graph) hyps
    val _ = (#canonical graph) (hyps,result)
  in () end
'''
Path('.agent-files/structured-codec-001/recipe-graph.sml').write_text(engine)
p.write_text(s[:a] + engine + wrapper + s[b:])
