from pathlib import Path
E=Path(__file__).resolve().parent.parent

def rep(s,a,b):
 assert s.count(a)==1,(a[:100],s.count(a));return s.replace(a,b,1)
def block(s,start,end,label,eq='= let'):
 i=s.index(start);j=s.index(end,i);p=s[i:j].rstrip()
 p=p.replace(eq,'= hhRestoreCoarse.detail '+repr(label).replace("'",'"')+' (fn () => let',1)
 return s[:i]+p+')\n'+s[j:]
def value(s,start,end,label,aggregate=True):
 i=s.index(start);j=s.index(end,i);p=s[i:j].rstrip();head,expr=p.split(' = ',1)
 return s[:i]+head+' = hhRestoreCoarse.'+('detail' if aggregate else 'run')+' "'+label+'"\n        (fn () => '+expr+')\n'+s[j:]
p=E/'private/hhRestoreCoarse.sml';s=p.read_text()
s=rep(s,'  fun run label f =','  fun measure output f =')
s=rep(s,'      fun output value = Lock.synchronized lock\n        (fn () => rows := (label,value) :: !rows)\n    in DiagnosticProfile.run profile output f end','''    in DiagnosticProfile.run profile output f end
  fun run label f = measure (fn value => Lock.synchronized lock
    (fn () => rows := (label,value) :: !rows)) f
  type total = {calls:int,wall:Time.time,usr:Time.time,
                sys:Time.time,gc:Time.time}
  val totals = ref ([] : (string * total) list)
  val counters = ref ([] : (string * IntInf.int) list)
  fun add label amount = Lock.synchronized lock (fn () => let
    fun update [] = [(label,amount)]
      | update ((key,n)::rest) = if key=label then (key,n+amount)::rest
        else (key,n)::update rest
  in counters := update (!counters) end)
  fun detail label f = measure (fn ({wall,usr,sys,gc,...}:sample) =>
    Lock.synchronized lock (fn () => let
      fun update [] = [(label,{calls=1,wall=wall,usr=usr,sys=sys,gc=gc})]
        | update ((key,t:total)::rest) = if key=label then
            (key,{calls= #calls t+1,wall=Time.+(#wall t,wall),
              usr=Time.+(#usr t,usr),sys=Time.+(#sys t,sys),
              gc=Time.+(#gc t,gc)})::rest
          else (key,t)::update rest
    in totals := update (!totals) end)) f''')
s=rep(s,'    in List.app output (rev (!rows));','''      fun aggregate (label,{calls,wall,usr,sys,gc}:total) =
        TextIO.output (TextIO.stdErr,
          "COARSE_DETAIL {\\"phase\\":\\"" ^ label ^
          "\\",\\"calls\\":" ^ Int.toString calls ^
          ",\\"wall_ns\\":" ^ ns wall ^ ",\\"usr_ns\\":" ^ ns usr ^
          ",\\"sys_ns\\":" ^ ns sys ^ ",\\"gc_ns\\":" ^ ns gc ^ "}\\n")
      fun counter (label,n) = TextIO.output (TextIO.stdErr,
        "COARSE_COUNTER {\\"name\\":\\"" ^ label ^
        "\\",\\"value\\":" ^ IntInf.toString n ^ "}\\n")
    in List.app output (rev (!rows));
       List.app aggregate (rev (!totals));
       List.app counter (rev (!counters));''')
p.write_text(s)
p=E/'private/hhLearnDelta.sml';s=p.read_text()
s=rep(s,'val _ = control_preflight meter arena','val _ = hhRestoreCoarse.run "v2-control-preflight"\n          (fn () => control_preflight meter arena)')
# Preserve the existing outer coarse labels; detail is nested and aggregate.
s=rep(s,'(fn () => payload_preflight meter arena view)','(fn () => hhRestoreCoarse.detail "preflight-payload"\n            (fn () => payload_preflight meter arena view))')
s=rep(s,'(fn () => source_preflight meter arena view)','(fn () => hhRestoreCoarse.detail "preflight-source"\n            (fn () => source_preflight meter arena view))')
s=block(s,'      fun goal_walk collect i = let','      fun finish_goal','goal-walk')
s=rep(s,'fun goal_walk collect i = hhRestoreCoarse.detail "goal-walk"','fun goal_walk collect i = hhRestoreCoarse.detail\n        (if collect then "goal-walk-plan" else "goal-walk-length")')
s=rep(s,'metadata= !metadata+32+96*hyp_count,node_count= !next} end)', 'metadata= !metadata+32+96*hyp_count,node_count= !next} end)') # exact assertion
s=block(s,'      fun goal_length i = let','      fun goal_plan','goal-length-only')
s=value(s,'        val value = if not render','        val _ = finish_goal','flat-emission-or-validation')
s=rep(s,'hhRestoreCoarse.detail "flat-emission-or-validation"','hhRestoreCoarse.detail\n          (if render then "flat-emission" else "flat-validation")')
# Definition loops measured once per owner, including all type and term nodes.
i=s.index('      val _ = Vector.appi (fn (i,value) => define i',s.index('fun new_v2_certificates_source'))
j=s.index('      (* Register each source/current',i)
piece=s[i:j].rstrip()
s=s[:i]+'      val (offset,term_id) = hhRestoreCoarse.detail "static-recipe-graph"\n        (fn () => let\n'+piece+'\n        in (offset,term_id) end)\n'+s[j:]
s=block(s,'      fun neutral descriptor goal = let','      fun live ','row-neutral')
s=block(s,'      fun live proof = let','      fun use_neutral','row-live') if '      fun live proof = let' in s else s
s=block(s,'      fun captured_binding_exact owner','      val _ = check_current ()\n    in {neutral','captured-binding-exact',eq='= let')

# Target cache miss only; cache hits do not pay a clock.
i=s.index('      fun target i =');j=s.index('      fun rebind i',i);piece=s[i:j]
piece=rep(piece,'| NONE => let','| NONE => hhRestoreCoarse.detail "target-miss" (fn () => let')
piece=rep(piece,'| NONE => raise UnavailableBinding end','| NONE => raise UnavailableBinding end)')
s=s[:i]+piece+s[j:]
s=value(s,'        val hashes = unique Int.compare','        val _ = checked_goal ()','feature-validation') if False else s
# Hash list plus equality remain together and in the original order.
a='''        val hashes = unique Int.compare
          (map (#hash feature_hash) (V2Syntax.refs_list meter raw))
        val _ = if hashes=V2Syntax.vector_list features then () else
          raise Fail "feature hashes"'''
b='''        val _ = hhRestoreCoarse.detail "feature-validation" (fn () => let
          val hashes = unique Int.compare
            (map (#hash feature_hash) (V2Syntax.refs_list meter raw))
        in if hashes=V2Syntax.vector_list features then () else
          raise Fail "feature hashes" end)'''
s=rep(s,a,b)
s=block(s,'      fun row ({document=d,premises,origins,representative,bytes,','      val restored_rows','row-total')
s=block(s,'      fun target_document d = if is_compact then let','      fun row ({document=d','document-projection',eq='= if is_compact then let') if False else s
s=value(s,'        val projected = if authorized','        val _ = #current proofs ()\n      in (original,projected)','row-projection')
# Existing whole restore publication wrapper stays unchanged; callback totals nest.
s=block(s,'            fun batch_premises indexed_ps','            (* Admission still owns','publication-premises')
s=block(s,'            fun batch_df ','            (* A wire ID','publication-df')
s=block(s,'            fun batch_counts indexed_ps','            fun insert_active','publication-counts')
s=value(s,'            val selected = List.concat','            (* The unpublished','publication-selected')
s=value(s,'            val df = Redblackmap.fromOrderedList','            (* Exact interning','df-freeze')
s=value(s,'            val premise_ids = Redblackmap.fromOrderedList','            val projection = State','premise-ids-freeze')
s=rep(s,'registration of SOME state => state','registration of SOME state =>\n                    (hhRestoreCoarse.add "retained-bulk" 1; state)')
s=rep(s,'SOME state => state | NONE => generic_active ())','SOME state => (hhRestoreCoarse.add "active-bulk" 1; state)\n                     | NONE => generic_active ())')
s=rep(s,'fun generic_active () =\n              foldl insert_active (empty ctx) selected','fun generic_active () =\n              (hhRestoreCoarse.add "active-fallback" 1;\n               foldl insert_active (empty ctx) selected)')
s=rep(s,'    val _ = if size wire>=24 andalso size wire<=Codec.limit then () else', '    val _ = hhRestoreCoarse.add "outer-shared-world"\n      (if Option.isSome world then 1 else 0)\n    val _ = if size wire>=24 andalso size wire<=Codec.limit then () else')
# Snapshot strict work/scratch totals once on the actual successful owner path.
s=rep(s,'      val _ = #current proofs ()\n    in loaded end) ()','''      val _ = #current proofs ()
      val V2Syntax.Meter {work,peak,...}=meter
      val Work {index,expansion,...}= !work
      val _ = hhRestoreCoarse.add "owner-index-work" (!index)
      val _ = hhRestoreCoarse.add "owner-expansion-work" (!expansion)
      val _ = hhRestoreCoarse.add "owner-scratch-peak" (IntInf.fromInt(!peak))
    in loaded end) ()''')
s=rep(s,'val _ = finish_goal metadata node_count','val _ = finish_goal metadata node_count') if False else s
p.write_text(s)
p=E/'private/hhLearnDelta.sml';s=p.read_text()
s=rep(s,'      in {length=goal_length,ordered=ordered,nodes_size=nodes_size,','''      val _ = hhRestoreCoarse.add
        (if collect then "goal-plan-nodes" else "goal-length-nodes")
        (IntInf.fromInt(!next))
      in {length=goal_length,ordered=ordered,nodes_size=nodes_size,''')
s=rep(s,'val values=canonical_ranks meter arena view','''val values=hhRestoreCoarse.detail "canonical-ranks"
              (fn () => canonical_ranks meter arena view)''')
s=rep(s,'      val (offset,term_id) = hhRestoreCoarse.detail','''      val _ = hhRestoreCoarse.add "static-definition-count"
        (IntInf.fromInt count)
      val (offset,term_id) = hhRestoreCoarse.detail''')
p.write_text(s)
p=E/'private/hhMePo.sml';s=p.read_text()
s=rep(s,'    let val facts = map with_indices cached\n    in {current_theory', '''    let val facts = map with_indices cached
        val _ = hhRestoreCoarse.add "mepo-feature-profiles"
          (IntInf.fromInt(!profile_count))
        val _ = hhRestoreCoarse.add "mepo-score-profiles"
          (IntInf.fromInt(!score_count))
    in {current_theory''')
s=rep(s,'          val value = eligible_score fact','          val _ = coarse_score_misses := !coarse_score_misses+1\n          val value = eligible_score fact')
s=rep(s,'    (* Immutable context weights are shared; membership and dirty stamps',
  '    val coarse_score_misses = ref 0\n    (* Immutable context weights are shared; membership and dirty stamps')
s=rep(s,'    rank_with default_fudge prepare prepare_dirty context goal max_facts','''    let val result =
          rank_with default_fudge prepare prepare_dirty context goal max_facts
        val _ = hhRestoreCoarse.add "mepo-score-miss"
          (IntInf.fromInt(!coarse_score_misses))
    in result end''')
p.write_text(s)
print('Detailed timing source prepared; no native executed')
