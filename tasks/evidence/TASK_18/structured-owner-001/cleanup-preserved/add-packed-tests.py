from pathlib import Path
p=Path('src/holyhammer/delta-codec-test/run.sh');s=p.read_text()
s=s.replace('  val test_compact_materializer : string -> bool','  val test_packed_programs : string -> bool\n  val test_compact_materializer : string -> bool',1)
helper='''fun test_packed_programs wire = let
  val meter as V.Meter {scratch,...}=V.new_meter()
  val arena as {goals,bindings,documents,atoms,descriptors,...}=
    V.parse meter {owner=wire,start=0,len=size wire}
  val builder=V.new_program_builder meter (Vector.length goals)
  val view=V.materializer_with_capture (#capture builder) meter arena
  val _=V.payload_preflight meter arena view
  val _=V.source_preflight meter arena view
  val initial= !scratch
  val _= #enable builder ()
  val _=Vector.appi(fn(i,_)=> #validate_goal view i) goals
  val programs= #freeze builder ()
  val nd=Vector.length documents
  val lengths=Vector.tabulate(nd+Vector.length bindings,fn i=>
    if i<nd then #document_size view i else #binding_size view (i-nd))
  val keys={programs=programs,atoms=atoms,descriptors=descriptors,
    bindings=bindings,documents=documents,lengths=lengths,token=ref ()}
    :V.packed_keys
  val old=V.materializer meter arena
  fun equal values get expected=Vector.foldri
    (fn(i,_,ok)=>ok andalso get i=expected i) true values
  val bytes=equal goals (V.packed_goal_text keys) (#goal old) andalso
    equal bindings (fn i=>V.packed_text keys(nd+i)) (#binding old) andalso
    equal documents (V.packed_text keys) (#document old)
  fun text i=if i<nd then #document old i else #binding old(i-nd)
  val ranks=V.canonical_ranks_by meter (Vector.length lengths)
    (V.packed_compare keys)
  val oracle=V.canonical_text_ranks meter (Vector.length lengths) text
  val ordering=ranks=oracle andalso Vector.foldri(fn(i,_,ok)=>ok andalso
    List.all(fn suffix=>V.packed_compare_text keys(i,text i^suffix)=
      String.compare(text i,text i^suffix)) ["","x","\\000\\255"] andalso
    Vector.foldri(fn(j,_,good)=>good andalso
      V.packed_compare keys(i,j)=String.compare(text i,text j)) true lengths)
    true lengths
  fun index(true,i)=i | index(false,i)=nd+i
  fun validate(true,i)= #validate_document view i
    | validate(false,i)= #validate_binding view i
  val logical=V.logical_size_by meter arena
    (V.packed_length keys o index)
    (fn(k,s)=>V.packed_compare_text keys(index k,s)) validate
  val expected=V.logical_size meter arena old
  val old_scratch= !scratch
  val _= #close view ()
  val _= #close old ()
  val stable=V.packed_text keys 0=text 0
    handle _=>false
  (* Published bytes work after both original materializers close. *)
  val pure=Vector.foldri(fn(i,_,ok)=>ok andalso
    size(V.packed_text keys i)=Vector.sub(lengths,i)) true lengths
  val accounting=initial>=0 andalso old_scratch>= !scratch
  val _= #close builder ()
in bytes andalso ordering andalso logical=expected andalso pure andalso
  accounting end
'''
# stable deliberately must not call closed oracle; remove that unused binding.
helper=helper.replace('  val stable=V.packed_text keys 0=text 0\n    handle _=>false\n','')
assert s.count('fun test_compact_materializer wire = let')==1
s=s.replace('fun test_compact_materializer wire = let',helper+'fun test_compact_materializer wire = let')
p.write_text(s)
p=Path('src/holyhammer/delta-codec-test/selftest.sml');s=p.read_text();s+='''\nval _=check "packed programs: every constructor, exact bytes/ranks/logical size"
  (D.test_packed_programs (#wire v2_constructor_result))
val _=check "packed programs: framed controls and duplicate raw features"
  (D.test_packed_programs (#wire v2_collision_result))
''';p.write_text(s)
