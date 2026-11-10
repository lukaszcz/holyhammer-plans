from pathlib import Path
p=Path('src/holyhammer/delta-codec-test/run.sh');s=p.read_text();needle='cp "$source_dir/hhLearnDelta.sig" "$source_dir/hhLearnDelta.sml" "$stage/"';assert s.count(needle)==1;s=s.replace(needle,needle+'\n# Public numeric attachment uses the declared fixed HOLDIR implementation.\ncp "$HOLDIR/src/holyhammer/hhNB.sig" "$HOLDIR/src/holyhammer/hhNB.sml" \\\n  "$HOLDIR/src/holyhammer/hhNBData.sig" \\\n  "$HOLDIR/src/holyhammer/hhNBData.sml" "$stage/"')
s=s.replace('selftest.uo: hhLearnDelta.uo hhAuthority.uo','hhNBData.uo: hhLearnDelta.uo hhNB.uo\nselftest.uo: hhLearnDelta.uo hhAuthority.uo hhNB.uo hhNBData.uo')
p.write_text(s)
p=Path('src/holyhammer/delta-codec-test/checked-identity-inject.py');s=p.read_text();needle="    replace('val use_packed=compact_allowed andalso',";assert needle in s;s=s.replace(needle,'''    replace('''+"'''"+'''    fun packed_text (keys:packed_keys) i =
      packed_render (packed_length keys i) (packed_cursor keys i)'''+"'''"+''',
            '''+"'''"+'''    fun packed_text (keys:packed_keys) i =
      ((!test_identity_probe) "packed-text";
       packed_render (packed_length keys i) (packed_cursor keys i))'''+"'''"+''')
'''+needle);p.write_text(s)
p=Path('src/holyhammer/delta-codec-test/selftest.sml');s=p.read_text();assert s.endswith('end\n');s=s[:-4]+'''
val _=check "packed attachment: public indexed counts/ranks avoid text rendering"
  (let
    structure N=hhNB
    val data=ci_saved()
    val packed=ref false
    val _=D.test_checked_identity_probe(fn event=>
      if event="packed-enabled" then packed:=true else ())
    val actual=D.snapshot_projection(#1(ci_load true NONE data v2c_second))
    val _=D.test_checked_identity_probe(fn _=>())
    val facts=[("p",arithmeticTheory.ADD1),("alias",arithmeticTheory.ADD1)]
    val fs=Lib.mk_set(map aiLib.hash_string
      (mlFeature.sfea_of_goal true (dest_thm arithmeticTheory.ADD1)))
    val rows=[("p",Listsort.sort Int.compare fs)]
    val library=hhNBData.make {context= #target data,rows=rows,
      facts=facts,definitions=map #1 facts}
    fun observation origin=v2c_obs (#target data) (D.Saved "p")
      arithmeticTheory.ADD1 ["",v2c_collision,"a\\000","long-feature"]
      ["p","alias"] origin
    val ordinary=v2c_fold (#target data) [observation "z",observation "a"]
    val oracle=hhNBData.attach library ordinary
    val replay=N.attach (hhNBData.baseline library)
      {documents=D.document_entries ordinary,
       observations=D.observation_entries ordinary}
    val forced=ref 0
    val _=D.test_checked_identity_probe(fn event=>
      if event="packed-text" then
        (forced:= !forced+1;raise Fail "indexed attachment rendered") else ())
    val result=Exn.capture (hhNBData.attach library) actual
    val _=D.test_checked_identity_probe(fn _=>())
    val model=Exn.release result
    val names=N.names(hhNBData.baseline library)
    val all=Lib.mk_set(fs @ map aiLib.hash_string
      ["",v2c_collision,"a\\000","long-feature"])
    fun counts other=N.population model=N.population other andalso
      List.all(fn name=>N.counts model name=N.counts other name) names andalso
      List.all(fn f=>N.document_frequency model f=
        N.document_frequency other f) all
    val queries=[[],map(fn f=>(f,1.0)) all,[(987654,1.0)]]
    fun rank other q=N.rank other
      {pool=names,goal_features=q,n=length names}
  in !packed andalso !forced=0 andalso counts oracle andalso counts replay
    andalso List.all(fn q=>rank model q=rank oracle q andalso
      rank model q=rank replay q) queries end)
end
''';p.write_text(s)
