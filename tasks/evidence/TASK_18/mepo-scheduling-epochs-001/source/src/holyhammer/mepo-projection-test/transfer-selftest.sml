(* Preserve the benchmark's global bool theorem aliases. *)
open boolTheory
structure selftest = struct
open HolKernel testutils
structure H = holyHammer
fun require name = case OS.Process.getEnv name of
    SOME text => text | NONE => raise Fail ("missing " ^ name)
fun lines path = let
  val input=TextIO.openIn path
  fun loop acc = case TextIO.inputLine input of NONE=>rev acc
    | SOME line=>loop ((if String.isSuffix "\n" line then
        String.substring(line,0,size line-1) else line)::acc)
  val result=Exn.capture loop []
  val _=TextIO.closeIn input
  in Exn.release result end
fun ensure label okay = if okay then () else raise Fail label
val theories=lines (require "HHREF_THEORIES")
val rows=map (String.fields (fn c=>c= #"\t"))
  (lines (require "HHREF_GOALS"))
val _=ensure "fixed279theories/eightgoals"
  (length theories=279 andalso length rows=8)
val _=loadPath := lines (require "HHREF_PATHS") @ !loadPath
val _=List.app (fn thy=>load (thy ^ "Theory")) theories
val _=Theory.new_theory "ReferenceContext"
val matches=List.filter (fn row=>hd row="transfer/right_unique_EQ") rows
val (thy,name)=case matches of [[_,thy,name,"128"]]=>(thy,name)
  | _=>raise Fail "fixed transfer goal"
val goal=dest_thm (DB.fetch thy name)
val _=ensure "ordinary empty load skips learned state"
  (case H.hh_learning_load {path=require "HHREF_CHECKPOINT",
      recorder=NONE,methods=["mepo"]} of H.LearningSkipped=>true | _=>false)
val selection=H.select_current goal [("mepo",128)]
val actual=case H.selection_rankings selection of [("mepo",128,names)]=>names
  | _=>raise Fail "public transfer selection shape"
val _=H.selection_check selection
val resolved=H.selection_resolve selection actual
val expected=lines (require "HH_TRANSFER_EXPECTED")
val _=List.app (fn name=>print ("TRANSFER_RANK " ^ name ^ "\n")) actual
val _=tprint "fixed transfer public128 ranking matches frozen semantic oracle"
val _=if length expected=128 andalso actual=expected andalso
  map #1 resolved=actual then OK () else die "FAILED fixed transfer ranking"
end
