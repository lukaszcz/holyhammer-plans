"""Compare scalar-entry traversal with the exact reviewed835 function."""
from pathlib import Path
import sys


def before_end(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'


stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent
p = stage / 'hhLearnDelta.sml'
s = p.read_text()
a = '    fun materializer_with_stream '
assert s.count(a) == 1
s = s.replace(a, '    val test_graph_nodes_old = ref false\n' + a)
a = s.index('        fun begin_node offset bound d j = let\n')
start = s.rindex('      fun graph_node_collection ', 0, a)
end = s.index('      fun descriptor i =', a)
old = (here / 'reference/graph-nodes-835.sml').read_text()
assert old.startswith('      fun graph_nodes all_nodes i = let\n')
# The existing length injector already adds this observer to current code.
# Apply exactly that stage-only adapter to the frozen oracle as well.
a = '        val generation = !epoch\n'
assert old.count(a) == 1
old = old.replace(a, a + '        val _ = (!test_length_event)\n'
                  '          ("epoch",IntInf.fromInt generation)\n')
old = old.replace('fun graph_nodes all_nodes i',
                  'fun graph_nodes_old all_nodes i', 1)
current = s[start:end] + '''      fun graph_nodes_current all i =
        #1(graph_node_collection false all i)
'''
s = s[:start] + old + current + '''      fun graph_nodes all_nodes i =
        if !test_graph_nodes_old then graph_nodes_old all_nodes i
        else graph_nodes_current all_nodes i
      fun test_collection selected all i = if selected then
        graph_node_collection true all i else let
          val ids=graph_nodes all i
        in(ids,64*length ids)end
''' + s[end:]
s = s.replace('collect_nodes=graph_node_collection,',
              'collect_nodes=test_collection,')
p.write_text(before_end(s, (here / 'graph-nodes-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
names = ['semantics', 'failures', 'interrupts']
p.write_text(before_end(p.read_text(), ''.join(
    '  val test_graph_nodes_' + n + ' : unit -> bool\n' for n in names)))
p = stage / 'selftest.sml'
p.write_text(before_end(p.read_text(), '''
val _=check "graph nodes: shared DAG postorder, traces and work match"
  (D.test_graph_nodes_semantics())
val _=check "graph nodes: scratch, fuel, references and depth frontier match"
  (D.test_graph_nodes_failures())
val _=check "graph nodes: interruption cleanup and retry match old walker"
  (D.test_graph_nodes_interrupts())
'''))
