structure DiagnosticProfile =
struct
fun run profile output f =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val output_error = ref (NONE : exn option)
      fun emit rows = let
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original (fn _ => output rows)) ()
      in case result of Exn.Res () => ()
        | Exn.Exn error => output_error := SOME error end
      val result = Exn.capture (fn () => profile emit
        (fn () => Thread_Attributes.with_attributes original (fn _ => f ())) ()) ()
    in case result of
        Exn.Exn _ => Exn.release result
      | Exn.Res value => case !output_error of
          NONE => value | SOME error => Exn.reraise error
    end)
end

(* Inclusive coarse samples. The offline report removes nested intervals. *)
structure hhRestoreCoarse = struct
  type sample = {start:Time.time,finish:Time.time,wall:Time.time,
                 usr:Time.time,sys:Time.time,gc:Time.time}
  val lock = Lock.new "hhRestoreCoarse.rows"
  val rows = ref ([] : (string * sample) list)
  val crc_native = ref 0
  val crc_sml = ref 0
  val checked_text_count = ref 0
  fun run label f =
    let
      fun profile emit body () =
        let
          val wall = hhPostColdMonotonic.now ()
          val cpu = Timer.startCPUTimer ()
          val result = Exn.capture body ()
          val measured = Exn.capture (fn () =>
            let val finish = hhPostColdMonotonic.now ()
                val elapsed = Time.- (finish,wall)
                val {usr,sys} = Timer.checkCPUTimer cpu
                val gc = Timer.checkGCTime cpu
            in {start=wall,finish=finish,wall=elapsed,usr=usr,sys=sys,gc=gc} end) ()
          val _ = case measured of Exn.Res value => emit value
            | Exn.Exn error =>
                (case result of Exn.Exn original => Exn.reraise original
                  | Exn.Res _ => Exn.reraise error)
        in Exn.release result end
      fun output value = Lock.synchronized lock
        (fn () => rows := (label,value) :: !rows)
    in DiagnosticProfile.run profile output f end
  val scope = ref "restore"
  fun leg label f = run (!scope ^ "/" ^ label) f
  fun emit () =
    let
      fun ns value = IntInf.toString (Time.toNanoseconds value)
      fun output (label,{start,finish,wall,usr,sys,gc}:sample) =
        TextIO.output (TextIO.stdErr,
          "COARSE_RESTORE {\"phase\":\"" ^ label ^
          "\",\"start_ns\":" ^ ns start ^
          ",\"finish_ns\":" ^ ns finish ^
          ",\"wall_ns\":" ^ ns wall ^ ",\"usr_ns\":" ^ ns usr ^
          ",\"sys_ns\":" ^ ns sys ^ ",\"gc_ns\":" ^ ns gc ^ "}\n")
    in List.app output (rev (!rows));
       TextIO.output (TextIO.stdErr,
         "COARSE_CRC {\"native\":" ^ Int.toString (!crc_native) ^
         ",\"sml\":" ^ Int.toString (!crc_sml) ^ "}\n");
       TextIO.output (TextIO.stdErr,
         "COARSE_CHECKED_TEXT {\"count\":" ^
         Int.toString (!checked_text_count) ^ "}\n");
       TextIO.flushOut TextIO.stdErr end
end
