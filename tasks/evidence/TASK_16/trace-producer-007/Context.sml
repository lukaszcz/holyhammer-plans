structure Context :> Context =
struct

  val ERR = Feedback.mk_HOL_ERR "Context"


  (* ---------------------------------------------------------------------
       Locking model

       Reads (`snapshot`, `Data.get`): lock-free.  `t` is immutable, so
       a caller observing `Sref.value ctx` keeps a consistent view.

       Writes (`Data.write`, `Data.modify`, `update`, `gen_update`):
       hold `ctx_rwlock` on the read side and swap `ctx` atomically at
       the tail end.  Different-slot writers proceed concurrently.
       `Data.modify` additionally serialises same-slot writers via a
       per-slot `Lock.t`; the user callback runs under that Lock but
       *outside* `ctx`'s Sref mutex, so cross-slot callbacks (e.g.
       TypeBase.write → BasicProvers' registered update_fn → simp
       fullmake) don't deadlock on the shared Sref mutex.  Same-slot
       recursion inside `Data.modify`'s callback does deadlock —
       callers must not do it.

       `restore ctx'`: write side of `ctx_rwlock`.  Exclusive; waits
       for in-flight writers and blocks new ones.  Must not be called
       from inside a `Data.modify` callback (the calling thread holds
       the read side and would wait for itself).

       Why the `ctx` Sref mutex still exists once we have per-slot
       locks: `session_data` is a persistent Symtab, so a slot write is
       "read old pointer, compute new pointer, replace".  Two writers
       on different slots would each derive from the same old pointer
       and one would clobber the other's key.  The Sref mutex
       linearises that tail-end pointer swap.
     --------------------------------------------------------------------- *)

  type t = {
    termsig      : Type_dtype.holty KernelSig.symboltable,
    typesig      : int KernelSig.symboltable,
    current_thy  : string option,
    session_data : UniversalType.t Symtab.table,
    key          : unit ref
  }

  fun termsig      ({termsig,...} : t)      = termsig
  fun typesig      ({typesig,...} : t)      = typesig
  fun current_thy  ({current_thy,...} : t)  = current_thy
  fun session_data ({session_data,...} : t) = session_data
  fun snapshot_key ({key,...} : t) =
      QUse.trace_window "context" (fn () => key)
  fun term_name_exists c = KernelSig.nameExists (termsig c)

  fun map_termsig f {termsig, typesig, current_thy, session_data, key = _} =
      QUse.trace_window "context" (fn () =>
      {termsig = f termsig, typesig = typesig,
       current_thy = current_thy, session_data = session_data, key = ref ()})

  fun map_typesig f {termsig, typesig, current_thy, session_data, key = _} =
      QUse.trace_window "context" (fn () =>
      {termsig = termsig, typesig = f typesig,
       current_thy = current_thy, session_data = session_data, key = ref ()})

  fun map_current_thy f {termsig, typesig, current_thy, session_data, key = _} =
      QUse.trace_window "context" (fn () =>
      {termsig = termsig, typesig = typesig,
       current_thy = f current_thy, session_data = session_data, key = ref ()})

  fun map_session_data f
      {termsig, typesig, current_thy, session_data, key = _} =
      QUse.trace_window "context" (fn () =>
      {termsig = termsig, typesig = typesig,
       current_thy = current_thy, session_data = f session_data, key = ref ()})

  val initial : t = {
    termsig      = KernelSig.empty_table,
    typesig      = KernelSig.empty_table,
    current_thy  = NONE,
    session_data = Symtab.empty,
    key          = ref ()
  }

  val serial : IntInf.int Sref.t = Sref.new 0
  fun mutation_serial () =
      QUse.trace_window "context" (fn () => Sref.value serial)
  val restores : IntInf.int Sref.t = Sref.new 0
  fun restore_serial () =
      QUse.trace_window "context" (fn () => Sref.value restores)
  fun tick () = Sref.update serial (fn n => n + 1)

  val ctx : t Sref.t = Sref.new initial

  val ctx_rwlock : RWLock.t = RWLock.new "Context.ctx"

  fun snapshot () =
      QUse.trace_window "context" (fn () => Sref.value ctx)
  fun restore  c  =
      QUse.trace_window "context" (fn () =>
      RWLock.write_locked ctx_rwlock (fn () =>
        (tick (); Sref.update restores (fn n => n + 1);
         Sref.update ctx (fn _ => c))))

  fun update f =
      QUse.trace_window "context" (fn () =>
      RWLock.read_locked ctx_rwlock (fn () => (tick (); Sref.update ctx f)))

  fun gen_update f =
      QUse.trace_window "context" (fn () =>
      RWLock.read_locked ctx_rwlock (fn () => (tick (); Sref.gen_update ctx f)))

  structure Data =
  struct
    (* A slot carries the name it lives under in the session-data dict,
       the UniversalType wrap/unwrap closures produced by embed(), the
       empty value used when the slot has never been populated in the
       current context, and a per-slot Lock that serialises `modify`
       against itself. *)
    type 'a slot = {
      name   : string,
      lock   : Lock.t,
      wrap   : 'a -> UniversalType.t,
      unwrap : UniversalType.t -> 'a option,
      empty  : 'a,
      pp     : 'a -> string
    }

    (* Registration installs the empty seed into session_data under
       `name`, so duplicate `new` calls with the same name fail loudly
       instead of silently minting a shadow slot whose reads would
       later crash (valOf on a NONE unwrap from a foreign embed pair). *)
    fun new {name, empty, pp} =
        QUse.trace_window "context" (fn () =>
        let val (wrap, unwrap) = UniversalType.embed ()
            val () = tick ()
            val () = Sref.update ctx (fn c =>
                if Symtab.defined (session_data c) name then
                  raise ERR "Data.new"
                            ("slot with name \"" ^ name ^ "\" already exists")
                else
                  map_session_data (Symtab.update (name, wrap empty)) c)
        in {name = name,
            lock = Lock.new ("Context.slot." ^ name),
            wrap = wrap, unwrap = unwrap,
            empty = empty, pp = pp}
        end)

    fun get (slot : 'a slot) (c : t) =
        QUse.trace_window "context" (fn () =>
        case Symtab.lookup (session_data c) (#name slot) of
            NONE   => #empty slot
          | SOME u => valOf (#unwrap slot u))

    fun put (slot : 'a slot) v c =
        map_session_data (Symtab.update (#name slot, #wrap slot v)) c

    fun update (slot : 'a slot) f c =
        put slot (f (get slot c)) c

    (* Every component except this slot must still be the same immutable
       object.  In particular, equal-looking replacement slot values are not
       evidence that their dependent caches remain valid. *)
    fun same_except (slot : 'a slot) (left : t) (right : t) =
      QUse.trace_window "context" (fn () => let
        fun same_entries ([], []) = true
          | same_entries ((k, v) :: xs, (l, w) :: ys) =
              k = l andalso
              (if k = #name slot then
                 Option.isSome (#unwrap slot v) andalso
                 Option.isSome (#unwrap slot w)
               else PolyML.pointerEq (v, w)) andalso
              same_entries (xs, ys)
          | same_entries _ = false
      in
        PolyML.pointerEq (termsig left, termsig right) andalso
        PolyML.pointerEq (typesig left, typesig right) andalso
        current_thy left = current_thy right andalso
        same_entries (Symtab.dest (session_data left),
                      Symtab.dest (session_data right))
      end)

    fun write slot v =
        QUse.trace_window "context" (fn () =>
        RWLock.read_locked ctx_rwlock (fn () =>
          (tick (); Sref.update ctx (put slot v))))

    fun modify slot f =
        QUse.trace_window "context" (fn () =>
        RWLock.read_locked ctx_rwlock (fn () =>
          Lock.synchronized (#lock slot) (fn () =>
            let val new = f (get slot (Sref.value ctx))
            in tick (); Sref.update ctx (put slot new) end)))

    fun register spec =
        let val slot = new spec
        in {get = fn () => get slot (Sref.value ctx),
            write = write slot,
            modify = modify slot}
        end

    fun with_slot_value slot v f x =
        let val old = get slot (Sref.value ctx)
            val () = write slot v
            val r = f x handle e => (write slot old; raise e)
            val () = write slot old
        in r end
  end

end
