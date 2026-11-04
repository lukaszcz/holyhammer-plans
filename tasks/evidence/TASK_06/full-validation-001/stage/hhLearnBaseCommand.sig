signature hhLearnBaseCommand =
sig
  datatype coverage = Full | Partial

  type request =
    {manifest : string option,
     theories : string list,
     output_root : string option,
     resume : bool,
     coverage : coverage option}

  type result =
    {generation : hhLearnBase.generation,
     inventory : string,
     output_root : string,
     theories : string list,
     coverage : coverage}

  exception Usage of string

  val parse : string list -> request
  val validate_worker_generation :
    {selected : hhTheoryInventory.entry, output_root : string} ->
    hhLearnBase.generation -> hhLearnBase.generation
  val execute : request -> result
  val main : string list -> unit
end
