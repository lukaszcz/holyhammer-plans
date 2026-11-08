from pathlib import Path
p=Path('src/holyhammer/hhLearnDelta.sml');s=p.read_text()
anchor='fun codec_string_compare (a,b) = let'
helper='''(* The same prefix debit schedule for owned strings and checked views.
   Callers establish bounds and account for comparison steps/cache policy. *)
fun codec_compare_ranges (a,astart,alen,b,bstart,blen) = let
  val limit = Int.min (alen,blen)
  fun mismatch start i = let
    val x = String.sub (a,astart+i) and y = String.sub (b,bstart+i)
  in if x=y then mismatch start (i+1)
     else ((!codec_compare_bytes) (i-start+1); Char.compare (x,y)) end
  fun scan i = if i=limit then Int.compare (alen,blen) else let
    val amount = Int.min (2048,limit-i)
    val order = Substring.compare
      (Substring.substring (a,astart+i,amount),
       Substring.substring (b,bstart+i,amount))
  in if order=EQUAL then
       ((!codec_compare_bytes) amount; scan (i+amount))
     else mismatch i i end
in scan 0 end
'''
assert s.count(anchor)==1;s=s.replace(anchor,helper+anchor)
old='''  fun compare () = let
    val limit = Int.min (size a,size b)
    fun mismatch start i = let
      val x = String.sub (a,i) and y = String.sub (b,i)
    in if x = y then mismatch start (i+1)
       else ((!codec_compare_bytes) (i-start+1); Char.compare (x,y)) end
    fun scan i = if i = limit then Int.compare (size a,size b) else let
      val amount = Int.min (2048,limit-i)
      val order = if i=0 andalso size a=size b andalso size a<=2048 then
          String.compare (a,b)
        else Substring.compare
          (Substring.substring (a,i,amount),Substring.substring (b,i,amount))
    in if order=EQUAL then
         ((!codec_compare_bytes) amount; scan (i+amount))
       else mismatch i i end
  in scan 0 end'''
new='''  fun compare () = codec_compare_ranges (a,0,size a,b,0,size b)'''
assert s.count(old)==1;s=s.replace(old,new)
anchor='''  fun nat s = let'''
helper='''  (* Differing lengths exclude pointer equality. Short pairs cannot use
     the owned comparator's pointer cache; all other cases retain it. *)
  fun span_compare (a : frame_span,b : frame_span) = let
    val unmetered =
      PolyML.pointerEq (!codec_compare_bytes,codec_compare_bytes_noop) andalso
      PolyML.pointerEq (!codec_compare_steps,codec_compare_steps_noop)
  in if unmetered then Substring.compare
       (Substring.substring (#owner a,#start a,#len a),
        Substring.substring (#owner b,#start b,#len b))
     else if #len a = #len b orelse Int.min (#len a,#len b) >= 4096 then
       codec_string_compare (span_text a,span_text b)
     else let
       val _ = (!codec_compare_steps) ()
       val _ = case !codec_compare_cache of NONE => () | SOME _ =>
         let val (hits,misses) = !codec_compare_stats
         in codec_compare_stats := (hits,misses+1) end
     in codec_compare_ranges
       (#owner a,#start a,#len a,#owner b,#start b,#len b) end
  end
  fun span_hash ({owner,start,len}:frame_span) = let
    fun loop i value = if i=len then value else
      loop (i+1) ((value*263 + Char.ord (String.sub (owner,start+i)))
        mod hash_modulo)
  in loop 0 0 end
'''
assert s.count(anchor)==1;s=s.replace(anchor,helper+anchor)
old='''  fun document goal_for active key compatibility schema subject features = let
    val (subj, fs) = case fields "document" key of [c,s,u,f] =>
      if same (c,compatibility) andalso same (s,schema)
      then (u, fields "features" f)
      else raise Fail "document context" | _ => raise Fail "document shape"
    val _ = if ordered codec_string_compare fs andalso
               length fs <= #features limits
            then () else raise Fail "features"
    val actual = unique Int.compare (map hash_string fs)
    val _ = if actual = features then () else raise Fail "feature hashes"
    val _ = case (frames subj,subject) of
        (["anonymous",g],NONE) => goal_for compatibility active g
      | (["saved",s],SOME expected) =>
          if same (s,expected) then saved goal_for active compatibility s
          else raise Fail "saved subject"
      | _ => raise Fail "subject"
  in length fs end'''
new='''  fun document goal_for active key compatibility schema subject features = let
    val wire = {owner=key,start=0,len=size key}
    val (subj, fs) = case span_fields "document" wire of [c,s,u,f] =>
      if same (span_text c,compatibility) andalso same (span_text s,schema)
      then (u, span_fields "features" f)
      else raise Fail "document context" | _ => raise Fail "document shape"
    val _ = if ordered span_compare fs andalso length fs <= #features limits
            then () else raise Fail "features"
    val actual = unique Int.compare (map span_hash fs)
    val _ = if actual = features then () else raise Fail "feature hashes"
    val _ = case (span_frames subj,subject) of
        ([tag,g],NONE) => if span_text tag="anonymous" then
            goal_for compatibility active (span_text g)
          else raise Fail "subject"
      | ([tag,s],SOME expected) => if span_text tag="saved" then
          let val text = span_text s in
            if same (text,expected) then saved goal_for active compatibility text
            else raise Fail "saved subject"
          end else raise Fail "subject"
      | _ => raise Fail "subject"
  in length fs end'''
assert s.count(old)==1;s=s.replace(old,new)
old='''        | NONE => (case fields "saved-premise" name of
            [old,n,statement] => let
              val candidate = if old=now then name else
                sequence "saved-premise" [now,n,statement]
              val actual = Redblackmap.peek (target_names,n)'''
new='''        | NONE => (case span_fields "saved-premise"
            {owner=name,start=0,len=size name} of
            [old,n,statement] => let
              val old = span_text old and n = span_text n
              val candidate = if old=now then name else
                sequence "saved-premise" [now,n,span_text statement]
              val actual = Redblackmap.peek (target_names,n)'''
assert s.count(old)==1;s=s.replace(old,new)
old='''                val (subj,fs) = case fields "document" key of [_,_,u,f] => (u,f)
                  | _ => raise Fail "rebind document"
                val compatible = compatibility=now
                val (subject,subj',unchanged) =
                  case (frames subj,subject_ref) of
                    (["anonymous",g],NONE) =>
                      (if Array.sub (active_documents,key_id) then ()
                       else goal_for now true g;
                       (NONE,if compatible then subj else
                         sequence "anonymous" [g],compatible))
                  | (["saved",v],SOME refvalue) =>
                      let
                        val (v',_) = rebind_saved refvalue
                        val unchanged = compatible andalso v'=v
                      in (SOME v',if unchanged then subj else
                            sequence "saved" [v'],unchanged) end
                  | _ => raise Fail "rebind subject"
                val newkey = if unchanged then key else
                  sequence "document" [now,schema,subj',fs]'''
new='''                val (subj,fs) = case span_fields "document"
                    {owner=key,start=0,len=size key} of
                    [_,_,u,f] => (u,f) | _ => raise Fail "rebind document"
                val compatible = compatibility=now
                val (subject,changed) = case (span_frames subj,subject_ref) of
                    ([tag,g],NONE) => if span_text tag="anonymous" then
                      (if Array.sub (active_documents,key_id) then ()
                       else goal_for now true (span_text g);
                       (NONE,if compatible then NONE else
                         SOME (sequence "anonymous" [span_text g])))
                      else raise Fail "rebind subject"
                  | ([tag,v],SOME refvalue) => if span_text tag="saved" then
                      let
                        val (v',_) = rebind_saved refvalue
                        val unchanged = compatible andalso
                          Substring.compare (Substring.full v',
                            Substring.substring
                              (#owner v,#start v,#len v))=EQUAL
                      in (SOME v',if unchanged then NONE else
                            SOME (sequence "saved" [v'])) end
                      else raise Fail "rebind subject"
                  | _ => raise Fail "rebind subject"
                val newkey = case changed of NONE => key | SOME subj' =>
                  sequence "document" [now,schema,subj',span_text fs]'''
assert s.count(old)==1;s=s.replace(old,new)
p.write_text(s)
