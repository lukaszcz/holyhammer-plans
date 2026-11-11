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
val _=check "live symbols: same postorder symbols and fewer returned cells"
  (D.test_live_symbol_selection())
val _=check "live symbols: exact work, scratch, depth and malformed frontiers"
  (D.test_live_symbol_frontiers())
val _=check "live symbols: exact IRQ cleanup and retry ledger"
  (D.test_live_symbol_interrupts())
val live_symbol_thm=DB.fetch "bool" "TRUTH"
val live_symbol_ctx=D.context{environment=Context.snapshot(),
  compatibility="live symbol fixture",schema="live symbol schema",
  facts=[("p",live_symbol_thm),("alias",live_symbol_thm)]}
val _=check "live symbols: public bytes and callbacks, literal custom fallback"
  (D.test_live_symbol_world live_symbol_ctx live_symbol_thm)

end
