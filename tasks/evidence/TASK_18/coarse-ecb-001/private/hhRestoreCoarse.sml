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
  fun measure output f =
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
    in DiagnosticProfile.run profile output f end
  fun run label f = measure (fn value => Lock.synchronized lock
    (fn () => rows := (label,value) :: !rows)) f
  type total = {calls:int,wall:Time.time,usr:Time.time,
                sys:Time.time,gc:Time.time}
  val totals = ref ([] : (string * total) list)
  val counters = ref (map (fn name => (name,0 : IntInf.int))
    ["outer-shared-world",
     "active-bulk",
     "active-fallback",
     "retained-bulk",
     "static-definition-count",
     "goal-plan-nodes",
     "goal-length-nodes",
     "mepo-feature-profiles",
     "mepo-score-profiles",
     "mepo-score-miss",
     "owner-index-work",
     "owner-expansion-work",
     "owner-scratch-peak"])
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
    in totals := update (!totals) end)) f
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
      fun aggregate (label,{calls,wall,usr,sys,gc}:total) =
        TextIO.output (TextIO.stdErr,
          "COARSE_DETAIL {\"phase\":\"" ^ label ^
          "\",\"calls\":" ^ Int.toString calls ^
          ",\"wall_ns\":" ^ ns wall ^ ",\"usr_ns\":" ^ ns usr ^
          ",\"sys_ns\":" ^ ns sys ^ ",\"gc_ns\":" ^ ns gc ^ "}\n")
      fun counter (label,n) = TextIO.output (TextIO.stdErr,
        "COARSE_COUNTER {\"name\":\"" ^ label ^
        "\",\"value\":" ^ IntInf.toString n ^ "}\n")
    in List.app output (rev (!rows));
       List.app aggregate (rev (!totals));
       List.app counter (rev (!counters));
       TextIO.output (TextIO.stdErr,
         "COARSE_CRC {\"native\":" ^ Int.toString (!crc_native) ^
         ",\"sml\":" ^ Int.toString (!crc_sml) ^ "}\n");
       TextIO.output (TextIO.stdErr,
         "COARSE_CHECKED_TEXT {\"count\":" ^
         Int.toString (!checked_text_count) ^ "}\n");
       TextIO.flushOut TextIO.stdErr end
end
