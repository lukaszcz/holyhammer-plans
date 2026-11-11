(* FIPS 180-4 known answers, block-padding boundaries, and the hard bound. *)
fun tprint s = print (StringCvt.padRight #" " 75 s)
fun die s = (print (s ^ "\n"); OS.Process.exit OS.Process.failure)
fun check label input expected =
  (tprint label;
   if TheorySHA256.digest input = SOME expected then print "OK\n"
   else die "FAILED")
fun repeated n = CharVector.tabulate (n, fn _ => #"a")

val _ = check "SHA-256 empty" ""
  "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
val _ = check "SHA-256 abc" "abc"
  "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
val _ = check "SHA-256 multiple blocks"
  "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"
  "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
val vectors =
  [(55,"9f4390f8d30c2dd92ec9f095b65e2b9ae9b0a925a5258e241c9f1e910f734318"),
   (56,"b35439a4ac6f0948b6d6f9e3c6af0f5f590ce20f1bde7090ef7970686ec6738a"),
   (63,"7d3e74a05d7db15bce4ad9ec0658ea98e3f06eeecf16b4c6fff2da457ddc2f34"),
   (64,"ffe054fe7ae0cb6dc65c3af9b61d5209f439851db43d0ba5997337df154668eb"),
   (65,"635361c48bb9eab14198e76ea8ab7f1a41685d6ad62aa9146d301d4f17eb0ae0"),
   (127,"c57e9278af78fa3cab38667bef4ce29d783787a2f731d4e12200270f0c32320a"),
   (128,"6836cf13bac400e9105071cd6af47084dfacad4e5e302c94bfed24e013afb73e"),
   (1000000,
    "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0")]
val _ = app (fn (n,h) => check ("SHA-256 " ^ Int.toString n ^ " bytes")
  (repeated n) h) vectors
val _ = check "SHA-256 all byte values"
  (String.implode (List.tabulate (256, Char.chr)))
  "40aff2e9d2d8922e47afd4648e6967497158785fbd1da870e7110266bf944880"
(* Independent binary vectors exercise carries, embedded NUL bytes and both
   sides of the SHA-256 padding boundary. Expected values use hashlib. *)
val binary_vectors =
  [(1,
    "ab897fbdedfa502b2d839b6a56100887dccdc507555c282e59589e06300a62e2"),
   (2,
    "c756bd104d1406ec2c380c268dbef88fd2082819c15a21c8644bcd8e8de4bc96"),
   (3,
    "2b8c60738b844cd8716c5134363930fbc133c1f41cc0e568dfd0b4106a7b65e1"),
   (57,
    "579e08b0aa0a7cb68eed325a658ecc20557e144ffd5c5d9addaa84055fc51566"),
   (119,
    "175624f0f95b0a47a1b3b52f5b149f88802d3822b184325d0c20a1a7c132a687"),
   (120,
    "0598a3d8b5a82710dda54f05c4aa11fdd1c0aa5fafb216840fccbae323f07520"),
   (129,
    "d672408e0571636ea21092304eb31ba8fc1fbffc5d5ea6531d62b072714599db"),
   (255,
    "6d59f1b3a886e8cb813e77d1f0ca0ea63ed8aa8f52511c4a438efb6a4a51d1ff"),
   (256,
    "8e5ed1e6474d39bf1594411085e7a50c15aabaa768e633ebf0960ce20e84e336"),
   (257,
    "dd31e55fd954d9edc9e29f8e078387f0dd38e8ea832376311820de6322cdb0d1"),
   (4095,
    "66f39c4765119a21f5af5de45c21baa547434fbe4c4b355cad80ce76f7e7d3cb"),
   (4096,
    "f965b526538d757ca2d6114af6517c57cbcb3650b71d8cfb92046a04ef2f566b")]
val _ = app (fn (n,h) => check
  ("SHA-256 binary " ^ Int.toString n ^ " bytes")
  (CharVector.tabulate (n,fn i => Char.chr ((i*73+19) mod 256))) h)
  binary_vectors
(* Optional slow boundary test: run the normal selftest with
   HOL_SHA256_LONG_SELFTEST=1. The expected digest was independently
   calculated with Python hashlib over 16 MiB of ASCII 'a'. *)
val _ = if OS.Process.getEnv "HOL_SHA256_LONG_SELFTEST" = SOME "1" then
  check "SHA-256 16 MiB limit" (repeated (16 * 1024 * 1024))
    "5b6ff2e19d0da0fe323061018fc381393492884e74af8296c81ab9cb2694783a"
  else ()
val _ = tprint "SHA-256 rejects 16 MiB plus one"
val _ = if TheorySHA256.digest (repeated (16 * 1024 * 1024 + 1))
    = NONE then print "OK\n" else die "FAILED"


(* The DB owns binding identity; immutable theorem representation does not.
   These run in the existing --poly_not_hol postkernel selftest, before any
   boolTheory dependency. ASSUME needs only a boolean variable, not constants.
   Keep all context mutations local to this terminating regression process. *)
structure BindingIdsCoreSelftest = struct
open HolKernel
fun expect label okay =
  (tprint ("DB binding IDs: " ^ label);
   if okay then print "OK\n" else die "FAILED")
val original=Context.snapshot()
val _=Theory.new_theory "BindingIdsCore"
val empty=Context.snapshot()
val info={private=false,loc=DB.Unknown,class=DB.Thm}:DB.thminfo
val theorem=Thm.ASSUME(Term.mk_var("binding_ids_p",Type.bool))
val thy=Theory.current_theory()
fun named context owner name =
  valOf(DB.binding_id_in context {Thy=owner,Name=name})
fun local_id context name=valOf(DB.local_binding_id_in context name)
fun same a b=DB.same_binding_id(a,b)
fun absent value=not(Option.isSome value)
val receipt=DB.bindl_import_with_ids "BindingIdsImported"
  [("Case",theorem,info),("case",theorem,info)]
val imported=Context.snapshot()
val upper=named imported "BindingIdsImported" "Case"
val lower=named imported "BindingIdsImported" "case"
val _=expect "atomic import receipt preserves case-sensitive bindings"
  (length receipt=2 andalso
   same (#2(hd receipt)) upper andalso same (#2(hd(tl receipt))) lower
   andalso not(same upper lower) andalso
   absent(DB.binding_id_in imported {Thy="BindingIdsImported",Name="CASE"}))
val _=DB.bindl "BindingIdsOther" [("other",theorem,info)]
val _=expect "unrelated named writes preserve imported IDs"
  (same upper (named (Context.snapshot()) "BindingIdsImported" "Case"))
val _=DB.bindl_import "BindingIdsImported" [("Case",theorem,info)]
val _=expect "same-value import replacement mints only the replaced ID"
  (not(same upper (named (Context.snapshot()) "BindingIdsImported" "Case"))
   andalso same lower
     (named (Context.snapshot()) "BindingIdsImported" "case")
   andalso same (#2(hd receipt)) upper)
val _=DB.bindl thy [("named",theorem,info)]
val prior=Context.snapshot()
val prior_id=named prior thy "named"
val _=DB.bindl thy [("named",theorem,info)]
val _=expect "ordinary same-value puts replace IDs and restore rolls back"
  (not(same prior_id (named (Context.snapshot()) thy "named")) andalso
   (Context.restore prior;
    same prior_id (named (Context.snapshot()) thy "named")))
val _=DB.store_local info "local-only" theorem
val local_before=local_id (Context.snapshot()) "local-only"
val _=DB.listDB()
val _=expect "search projections do not create named IDs or replace locals"
  (absent(DB.binding_id_in (Context.snapshot()) {Thy=thy,Name="local-only"})
   andalso same local_before (local_id (Context.snapshot()) "local-only"))
val _=DB.bindl thy [("local-only",theorem,info)]
val _=expect "local and actual named promotion have separate identities"
  (not(same local_before (named (Context.snapshot()) thy "local-only"))
   andalso same local_before (local_id (Context.snapshot()) "local-only"))
val _=DB.store_local info "local-only" theorem
val _=expect "same-value local replacement mints a fresh ID"
  (not(same local_before (local_id (Context.snapshot()) "local-only")))
val captured=Context.snapshot()
val _=Thm.setCT "OtherCurrent"
val _=expect "relative lookup uses the supplied historical context"
  (same prior_id (named captured "-" "named") andalso
   absent(DB.binding_id_in (Context.snapshot()) {Thy="-",Name="named"}))
val _=Context.restore captured
val _=Theory.save_thm("hooked",theorem)
val before_update=named (Context.snapshot()) thy "hooked"
val _=Theory.upd_binding "hooked" (fn metadata=>metadata)
val after_update=named (Context.snapshot()) thy "hooked"
val before_delete=Context.snapshot()
val _=Theory.delete_binding "hooked"
val _=expect "metadata update and deletion preserve exact binding identity"
  (not(same before_update after_update) andalso
   absent(DB.binding_id_in (Context.snapshot()) {Thy=thy,Name="hooked"}))
val _=Theory.save_thm("hooked",theorem)
val _=expect "delete/reinsert differs; exact restore recovers the old ID"
  (not(same after_update (named (Context.snapshot()) thy "hooked")) andalso
   (Context.restore before_delete;
    same after_update (named (Context.snapshot()) thy "hooked")))

(* Exercise the real ExportTheory purge hook, without introducing a test
   mutation API. Export into one owned temporary directory and remove it. *)
val _=Theory.new_constant("obsolete_binding_constant",Type.bool)
val stale=Thm.ASSUME(Term.mk_thy_const{Thy=thy,
  Name="obsolete_binding_constant",Ty=Type.bool})
val _=DB.bindl thy [("stale",stale,info),("kept",theorem,info)]
val before_purge=Context.snapshot()
val stale_id=named before_purge thy "stale"
val kept_id=named before_purge thy "kept"
val _=Theory.delete_const "obsolete_binding_constant"
val export_dir=OS.FileSys.tmpName()
val _=if OS.FileSys.access(export_dir,[]) then
  OS.FileSys.remove export_dir else ()
val _=OS.FileSys.mkDir export_dir
val cwd=OS.FileSys.getDir()
val interactive= !Globals.interactive
fun remove_directory directory = let
  val stream=OS.FileSys.openDir directory
  fun entries acc=case OS.FileSys.readDir stream of
      NONE=>acc | SOME name=>entries(name::acc)
  val names=entries [] before OS.FileSys.closeDir stream
  fun remove name=let val path=OS.Path.concat(directory,name)
    in if OS.FileSys.isDir path then remove_directory path
       else OS.FileSys.remove path end
  val _=List.app remove names
in OS.FileSys.rmDir directory end
val exported=Exn.capture(fn()=>
  (OS.FileSys.chDir export_dir; Globals.interactive:=false;
   Theory.export_theory()))()
val _=OS.FileSys.chDir cwd
val _=Globals.interactive:=interactive
val _=remove_directory export_dir
val _=Exn.release exported
val _=expect "purge removes stale IDs and preserves surviving bindings"
  (absent(DB.binding_id_in (Context.snapshot()) {Thy=thy,Name="stale"}) andalso
   same kept_id (named (Context.snapshot()) thy "kept") andalso
   (Context.restore before_purge;
    same stale_id (named (Context.snapshot()) thy "stale")))

val _=Context.restore empty
val journal=valOf(DB.start_local_journal())
val saved=Theory.save_thm("journal",theorem)
val _=DB.store_local info "journal-local" theorem
val named_id=named (Context.snapshot()) thy "journal"
val local_saved_id=local_id (Context.snapshot()) "journal-local"
val with_ids=valOf(DB.local_journal_snapshot_with_ids journal)
val plain=valOf(DB.local_journal_snapshot journal)
fun correct ((DB.NamedPut(owner,name,_,_),SOME id),delta)=
      owner=thy andalso name="journal" andalso same id named_id andalso delta=1
  | correct ((DB.LocalPut(name,_,_),SOME id),delta)=
      name="journal-local" andalso same id local_saved_id andalso delta=1
  | correct _=false
val _=expect "journal snapshots expose committed IDs with legacy compatibility"
  (#1 with_ids= #1 plain andalso length(#2 plain)=2 andalso
   length(#2 with_ids)=2 andalso List.all correct (#2 with_ids))
val _=PolyML.shareCommonData PolyML.rootFunction
val _=expect "sharing preserves ordinary binding IDs"
  (same named_id (named (Context.snapshot()) thy "journal") andalso
   same local_saved_id (local_id (Context.snapshot()) "journal-local"))
val _=expect "retained IDs cannot revive lost weak journal payloads"
  (DB.test_journal_forget_first() andalso
   absent(DB.local_journal_snapshot journal) andalso
   absent(DB.local_journal_snapshot_with_ids journal) andalso
   same local_saved_id (local_id (Context.snapshot()) "journal-local"))
val _=DB.test_journal_fail_next false
val failed=Exn.capture(fn()=>DB.store_local info "journal-local" theorem)()
val after_failure=local_id (Context.snapshot()) "journal-local"
val _=expect "post-commit journal failure keeps new ID and revokes authority"
  ((case failed of Exn.Exn(Fail "injected")=>true | _=>false) andalso
   not(same after_failure local_saved_id) andalso
   absent(DB.local_journal_snapshot_with_ids journal))
val _=DB.test_journal_fail_next true
val interrupted=Exn.capture(fn()=>
  DB.store_local info "journal-local" theorem)()
val _=expect "post-commit interrupt keeps new ID and dirty journal"
  ((case interrupted of Exn.Exn Interrupt=>true | _=>false) andalso
   not(same after_failure (local_id (Context.snapshot()) "journal-local"))
   andalso absent(DB.local_journal_snapshot journal))
val _=Context.restore original
end
