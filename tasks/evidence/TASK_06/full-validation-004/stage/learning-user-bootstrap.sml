(* Initialize the simp metadata provider before importing and capturing the
   sealed fixture.  Capture still precedes the worker's later library imports.
   This process chooses that genuine immutable context once, never redeclares
   any dropped name, and never rewinds the kernel allocation clock. *)
val _ = load "BasicProvers"
open hhLearnUserRestartFixtureTheory
val fixture_context = Context.snapshot ()
val _ = load "hhLearnSession"
val _ = Context.restore fixture_context
val _ = load "learning-process"
