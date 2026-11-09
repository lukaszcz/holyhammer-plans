# Independent external ADD1 fixture review

APPROVED: corrected source003
`855934f29d7c251c5d43f24900ca408575b2e58041a9f536e37b37a44d49c78a`.
No remaining findings. This is preparation/source approval, not execution.

Reviewed the declared selftest, command and README and their finite source
pins, then the exact corrected deltas. Source001's executable provenance
finding is closed: hhConfig.find_exec_with_env checks configured paths before
the environment. Source002 therefore adds the public, non-spawning
hhProver.find_exec check against the declared E path before measuring spawns.
A different configured path fails closed; user configuration is untouched.
The resolved path is logged. All original proof assertions and COMMAND bytes
are unchanged. Source003 only wraps README prose; its selftest and command
are byte-identical to source002, and all README lines are below 80 columns.
Earlier frozen versions remain retained.

Actual source/API checks:

- hhEval.sig exports execute_explicit_cell, append_journal and
  encode_journal_line. The normal bin/hol run selftest.sml path loads
  testutils, arithmeticTheory and hhEval from its declared ordinary cwd.
- selector_filter_and_maximum Deps is exactly ("deps",0). The Prover branch
  invokes rank once, so the fixture's callback assertions match that API.
  mlThmData resolves arithmeticTheory.ADD1 to DB.fetch "arithmetic" "ADD1";
  nfacts=1 checks that the exact supplied fact was actually resolved.
- execute_explicit_cell -> prover_cell_entry_with_premises_core calls
  hhProver.run directly. There is no hhCache/result-cache lookup on this
  path. hhProver.run -> run_async performs a fresh version probe, then
  run_async_probed -> run_async_command unconditionally starts the solver
  command. That run's output is parsed and saved under the owned out path.
  Therefore a cached theorem plus only a new version-probe spawn cannot
  satisfy this fixture. No extra cache controls or native probe is needed.
- The spawn counter is incremented only after successful fork. The fixture
  additionally requires SZS Theorem, nonempty used axioms, no error and
  recon_ok=SOME true/recon_method=SOME "metis". hhEval.reconstruct_with sets
  that success only after hhReconstruct.hh_reconstruct returns through its
  Metis tactic success path. ATP text alone cannot pass the assertion.
- The owned output directory must be absent; mkDir fails on reuse. Problem,
  debug output and public journal paths are confined below that directory.
  The fixture has no availability skip. Prover timeout=10 seconds and the
  prepared outer timeout=120 seconds are explicit.

This covers one real E invocation with kernel-checked Metis reconstruction;
it does not itself claim the separate learning/save/restart workflow.
Normal006 module/runtime and the selected E executable still require their
actual finite identity binding after that build and before root execution
approval. No native process, prover probe, configuration mutation, new test
framework or runtime qualification was performed during this review.
