"""Private source instrumentation; exact source patterns fail closed.

Retains prototype002's exception-safe reader and observer wrappers. The new
clock accumulates the union of fixed ordinary loader spans minus all masks.
No product file is edited and no native process is launched here.
"""
from pathlib import Path
import argparse
import prototype002_instrument as prototype

once = prototype.once
HERE = Path(__file__).resolve().parent


def quse(sig, sml):
    declarations = (HERE / 'clock.sml').read_text()
    fields = ('lookupVal', 'enterVal', 'allVal', 'lookupType', 'enterType',
              'allType', 'lookupFix', 'enterFix', 'allFix', 'lookupStruct',
              'enterStruct', 'allStruct', 'lookupSig', 'enterSig', 'allSig',
              'lookupFunct', 'enterFunct', 'allFunct')
    callbacks = ('command_open', 'begin_command', 'end_command', 'boundary',
                 'read_chunk', 'violation')
    declarations += '''
fun benchmark_mask f x = benchmark_charge (fn () => f x)
fun benchmark_namespace (ns : PolyML.NameSpace.nameSpace) = {
''' + ',\n'.join('  '+name+'=benchmark_mask (#'+name+' ns)'
                for name in fields) + '''
} : PolyML.NameSpace.nameSpace
fun benchmark_observer (hooks : observer) = {
  namespace=benchmark_namespace (#namespace hooks),
''' + ',\n'.join('  '+name+'=benchmark_mask (#'+name+' hooks)'
                for name in callbacks) + '\n} : observer\n'
    sml = once(sml, 'type passive_state =\n',
               declarations + '\ntype passive_state =\n')
    sml = once(sml, '    val hooks = !observer\n',
               '    val hooks = Option.map benchmark_observer (!observer)\n')
    exports = '''val benchmark_begin : unit -> unit
val benchmark_ordinary : (unit -> 'a) -> 'a
val benchmark_charge : (unit -> 'a) -> 'a
val benchmark_register_pool : string -> (unit -> bool) -> unit
val benchmark_registered_pools : unit -> string list
val benchmark_guard : unit -> bool
val benchmark_quiet : unit -> bool
val benchmark_can_export : unit -> bool
val benchmark_snapshot : unit ->
  {elapsed: Time.time, excluded: Time.time, ordinary: Time.time,
   valid: bool, active: int, begins: int, ends: int,
   charge_begins: int, charge_ends: int,
   threads: int, signals: int, main: bool, pools: bool}
'''
    sig = once(sig, 'val observer : observer option ref\n',
               'val observer : observer option ref\n' + exports)
    return sig, sml


def observer(sml):
    # Prototype002 enumerates all directly called observer callbacks, including
    # namespace writes, command_open, read_char and inline end_command handoff.
    sml = prototype.observer(sml)
    sml = once(sml, '  fun read_chunk text =',
               '  fun read_chunk_impl text =')
    sml = once(sml, '  fun flush_source () =',
               '  val read_chunk = benchmark_track read_chunk_impl\n'
               '  fun flush_source () =')
    sml = once(sml, '  fun benchmark_track f x =\n',
               '  fun benchmark_track_impl f x =\n')
    return once(sml, '  fun sha text =',
        '  fun benchmark_track f x = QUse.benchmark_charge\n'
        '    (fn () => benchmark_track_impl f x)\n  fun sha text =').replace(
            'Timer.', 'hhPostColdTimer.')


def reader(sig, sml):
    sig, sml = prototype.reader(sig, sml)
    # Whole prepare remains diagnostic: shared raw reading/parsing/decoding
    # is ordinary. Its byte-buffer copies and SHA, provenance ledger, theorem
    # dictionary and changed DB operation are charged conservatively in full.
    sml = once(sml, 'fun prepare path =\n',
        'fun benchmark_mask_measure cell f = QUse.benchmark_charge\n'
        '  (fn () => benchmark_charge cell f)\nfun prepare path =\n')
    for name in ('buffer', 'hashing', 'ledger', 'dictionary', 'database'):
        sml = sml.replace('benchmark_charge benchmark_' + name,
                          'benchmark_mask_measure benchmark_' + name)
    # Decoder callbacks may execute arbitrary registered setup. Mask the full
    # call, including pending-data bookkeeping, on both runtime roles.
    sml = once(sml, '    Theory.LoadableThyData.temp_encoded_update {',
        '    QUse.benchmark_charge (fn () =>\n'
        '    Theory.LoadableThyData.temp_encoded_update {')
    sml = once(sml, '      data = data\n    }\n',
               '      data = data\n    })\n')
    return sig.replace('Timer.', 'hhPostColdTimer.'), sml.replace(
        'Timer.', 'hhPostColdTimer.')


def theory(sml):
    # Both listener dispatch sites include every callback and its exceptions.
    target = 'Listener.call_listener delta_hook td'
    if sml.count(target) != 2:
        raise ValueError('expected exactly two theory listener dispatch sites')
    return sml.replace(target,
        '(QUse.benchmark_charge (fn () => Listener.call_listener delta_hook td))')


def future(sml):
    return once(sml, '\nfun count_workers state =', '''
val _ = QUse.benchmark_register_pool "Future" (fn () =>
  SYNCHRONIZED "benchmark_quiescence" (fn () =>
    let val {ready,pending,running,passive,urgent} = Task_Queue.status (!queue)
    in ready=0 andalso pending=0 andalso running=0 andalso passive=0 andalso
       urgent=0 andalso null (!canceled) andalso null (!workers) andalso
       (case !scheduler of NONE => true
         | SOME thread => not (Thread.isActive thread)) end))

fun count_workers state =''')


def event_timer(sml):
    return once(sml, '\n\n(* manager thread *)', '''

val _ = QUse.benchmark_register_pool "Event_Timer" (fn () =>
  Synchronized.value state |> (fn State {requests,status,manager} =>
    Requests.is_empty requests andalso status=Normal andalso
    (case manager of NONE => true
      | SOME thread => not (Thread.isActive thread))))

(* manager thread *)''')


def builder(sml):
    sml = prototype.builder(sml)
    return once(sml, '     PolyML.SaveState.saveChild\n',
        '     (if QUse.benchmark_can_export () then ()\n'
        '      else raise Fail "nonquiescent benchmark heap export");\n'
        '     PolyML.SaveState.saveChild\n')


def loader(sml):
    # Persistent source-loader seam, including modules loaded AFTER restart.
    # postcold_resolve is defined by the retained fresh-launcher source shim.
    sml = once(sml, 'fun quse s = let\n',
               'fun quse s = let\n  val s = postcold_resolve s\n')
    start = sml.index('fun findUo modPath [] = NONE\n')
    end = sml.index('\nval _ = holpathdb.extend_db', start)
    original = sml[start:end]
    primary = original.replace('findUo', 'postcold_findUo_primary')
    fallback = '''
fun findUo modPath search =
  case postcold_findUo_primary modPath search of SOME path => SOME path
  | NONE => let
      fun secondary [] = NONE
        | secondary (directory::rest) = let
            val path = OS.Path.mkCanonical (OS.Path.mkAbsolute
              {path=modPath,relativeTo=OS.Path.mkAbsolute
                {path=directory,relativeTo=HFS.getDir ()}})
          in case postcold_theory_fallback path of
              NONE => secondary rest
            | SOME target => if HFS.access (target,[]) then SOME target
                else raise Fail "qualified ordinary Theory artifact missing"
          end
    in secondary search end;
'''
    return sml[:start]+primary+fallback+sml[end:]


def early(sml, quse_source):
    a = quse_source.index("datatype 'a result =")
    b = quse_source.index('type passive_state =', a)
    safe = quse_source[a:b].replace('fun uninterruptible action =',
                                  'fun benchmark_uninterruptible action =')
    # This declaration precedes the first PolyThread alias. Capture the raw
    # runtime Thread attributes here; later modules capture the wrapped fork.
    safe = safe.replace('PolyThread.', 'Thread.')
    declarations = (safe + (HERE / 'monotonic.sml').read_text() + '\n' +
                    (HERE / 'thread-guard.sml').read_text())
    return once(sml, 'structure PolyThread = Thread;',
                declarations + '\nstructure PolyThread = Thread;')


def generate(root):
    def source(name):
        return (root / name).read_text()
    qsig, qsml = quse(source('tools-poly/poly/quse.sig'),
                     source('tools-poly/poly/quse.sml'))
    rsig, rsml = reader(source('src/postkernel/TheoryReader.sig'),
                       source('src/postkernel/TheoryReader.sml'))
    return {'quse.sig': qsig, 'quse.sml': qsml,
            'TheoryReader.sig': rsig, 'TheoryReader.sml': rsml,
            'Theory.sml': theory(source('src/postkernel/Theory.sml')),
            'hhGlobalObserver.sml': observer(
                source('src/holyhammer/hhGlobalObserver.sml')),
            'Future.sml': future(source(
                'src/portableML/poly/concurrent/Future.sml')),
            'Event_Timer.sml': event_timer(source(
                'src/portableML/poly/concurrent/Event_Timer.sml')),
            'hol.ML': builder(source('tools-poly/hol.ML')),
            'poly-init.ML': early(source('tools-poly/poly/poly-init.ML'),
                                  source('tools-poly/poly/quse.sml')),
            'poly-init2.ML': loader(source('tools-poly/poly/poly-init2.ML'))}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    outputs = generate(args.source)
    args.destination.mkdir(parents=True, exist_ok=False)
    for name, text in outputs.items():
        (args.destination / name).write_text(text)


if __name__ == '__main__':
    main()
