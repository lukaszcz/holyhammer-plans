structure hhPreparation :> hhPreparation =
struct

(* Attribute restoration must not replace the selected operation exception. *)
fun with_attributes attributes action =
  let
    val original = Thread_Attributes.get_attributes ()
    val entered = Exn.capture Thread_Attributes.set_attributes
      (Thread_Attributes.safe_interrupts attributes)
    val result = case entered of
        Exn.Res () => Exn.capture action original
      | Exn.Exn error => Exn.Exn error
    val restored = Exn.capture Thread_Attributes.set_attributes original
  in case (result, restored) of
      (Exn.Exn error, _) => Exn.reraise error
    | (_, Exn.Exn error) => Exn.reraise error
    | (Exn.Res value, Exn.Res ()) => value
  end

fun register action = with_attributes Thread_Attributes.no_interrupts
  (fn _ => action ())

fun map workers work values =
  (Task07Probe.hit "preparation";
  if workers < 1 orelse workers > 12 then
    raise Fail "preparation workers must be in 1..12"
  else if workers = 1 then List.map work values
  else
    let
      fun batch inputs = with_attributes Thread_Attributes.no_interrupts
        (fn original =>
        let
          fun restore f x = with_attributes original
            (fn _ => f x)
          val completed = Synchronized.var "preparation results" []
          val threads = ref []
          fun publish row = Synchronized.change completed (fn rows => row::rows)
          fun launch (index, value) =
            let
              fun run () =
                let val result = Exn.capture (restore work) value
                in publish (index, result) end
              val thread = Thread.fork (run,
                Thread_Attributes.convert_attributes
                  Thread_Attributes.no_interrupts)
            in threads := thread :: !threads end
          fun join () =
            if List.exists Thread.isActive (!threads) then
              (OS.Process.sleep (Time.fromMilliseconds 1); join ())
            else ()
          fun cancel () =
            (List.app (fn thread =>
               (Thread.interrupt thread handle _ => ())) (!threads); join ())
          fun await () = Synchronized.guarded_access completed (fn rows =>
            if length rows = length inputs then SOME (rows, rows) else NONE)
          val result = Exn.capture (fn () =>
            (List.app launch (Portable.enumerate 0 inputs);
             restore await ())) ()
          val _ = case result of Exn.Res _ => join () | Exn.Exn _ => cancel ()
          val rows = Listsort.sort
            (fn ((left, _), (right, _)) => Int.compare (left, right))
            (Exn.release result)
        in List.map (Exn.release o #2) rows end)
      fun loop [] = []
        | loop remaining =
            let val count = Int.min (workers, length remaining)
                val (inputs, rest) = Lib.split_after count remaining
            in batch inputs @ loop rest end
    in loop values end
)

end
