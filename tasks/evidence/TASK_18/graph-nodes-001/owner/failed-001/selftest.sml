structure selftest=struct
open HolKernel testutils
structure D=hhLearnDelta
fun check label value=(tprint label;if value then OK() else die label)
val _=check "graph nodes: shared DAG postorder, traces and work match"
  (D.test_graph_nodes_semantics())
val _=check "graph nodes: scratch, fuel, references and depth frontier match"
  (D.test_graph_nodes_failures())
val _=check "graph nodes: interruption cleanup and retry match old walker"
  (D.test_graph_nodes_interrupts())
end
