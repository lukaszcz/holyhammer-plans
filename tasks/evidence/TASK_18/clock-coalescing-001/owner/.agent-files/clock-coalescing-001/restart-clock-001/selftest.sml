(* Changed-clock smoke through the normal exported launcher/zero restore.
   No corpus, method, model or acceptance timing is run. *)
fun check label value =
  (print ((if value then "OK " else "FAIL ") ^ label ^ "\n");
   if value then () else raise Fail label)
val imports = TheoryReader.benchmark_imports ()
val _ = check "restored shared base remains code-only with zero imports"
  (#calls imports=0 andalso not (List.exists
    (fn name => name="boolTheory") (Meta.loaded ())))
val _ = QUse.benchmark_begin ()
val _ = QUse.benchmark_ordinary (fn () =>
  QUse.benchmark_charge (fn () => QUse.benchmark_charge (fn () =>
    QUse.benchmark_ordinary (fn () => ()))))
val first = QUse.benchmark_snapshot ()
val _ = check "real restored clock retains all logical nested scope counts"
  (#begins first=2 andalso #ends first=2 andalso
   #charge_begins first=2 andalso #charge_ends first=2 andalso
   #active first=0 andalso #valid first)
val _ = check "real restored clock union obeys unchanged duration bounds"
  (not (Time.< (#ordinary first,#excluded first)) andalso
   not (Time.< (#elapsed first,#ordinary first)) andalso
   #main first andalso #pools first andalso #threads first=2 andalso
   #signals first=1)
val attributes = PolyThread.Thread.getAttributes ()
val interrupted = Exn.capture (fn () => QUse.benchmark_charge
  (fn () => raise SML90.Interrupt)) ()
val failed = QUse.benchmark_snapshot ()
val _ = check "restored clock Interrupt retains balanced cleanup and attrs"
  ((case interrupted of Exn.Exn SML90.Interrupt => true | _ => false)
   andalso #active failed=0 andalso #begins failed= #ends failed
   andalso #charge_begins failed=3 andalso #charge_ends failed=3
   andalso not (#valid failed) andalso
   PolyThread.Thread.getAttributes () = attributes)
val final_imports = TheoryReader.benchmark_imports ()
val _ = check "clock-only restart qualification performed no dataset imports"
  (#calls final_imports=0)
