signature hhLearnBaseWorkerRetry =
sig
  exception InvalidHeap of string
  exception WorkerFailure of string

  val run :
    {heap_override : string option,
     executable : string,
     application_arguments : string list,
     result_path : string,
     diagnostic_path : string,
     label : string,
     launch : {argv : string list, diagnostic : string} -> OS.Process.status,
     decode : string -> 'a,
     emit : string -> unit} -> 'a
end
