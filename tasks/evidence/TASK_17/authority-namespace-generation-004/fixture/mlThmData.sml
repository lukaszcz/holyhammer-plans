structure mlThmData =
struct
  val entries : (string * Thm.thm) list ref = ref []
  fun unsafe_namespace_thms () = !entries
  fun set xs = entries := xs
end
