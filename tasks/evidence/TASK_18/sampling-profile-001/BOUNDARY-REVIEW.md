# Public restore sampling boundary review

APPROVED early frozen helper/boundary only; complete recipe, binding and actual execution remain separate gates. No findings. Read-only review; no native run, build, new helper tests or qualification.

DiagnosticProfile.sml SHA83f60168069ce02474041032751e565374b81a283cd8bbc18e8b3519b4581706 is exactly770 bytes, byte-identical to the retained coarse helper prefix and a substring of the earlier integrated decode-sampling helper. Independently verified all four HELPER-PROOF origin/report/result pins, including the retained report of eight precedence cases and actual successful ProfileTime run. No helper rewrite requires a new synthetic suite.

The helper masks profiling bookkeeping while restoring caller attributes for the body and output callback. It captures output errors so they cannot replace an existing body/profiler failure; a successful body with failed output is rejected. The unchanged versioned API starts before f and stops before invoking stream, including the body-exception arm; ProfileTime selects mode1, distinct from ProfileTimeThisThread mode6. See the [Poly/ML5.9.2 primary implementation](https://github.com/polyml/polyml/blob/v5.9.2/basis/FinalPolyML.sml#L1943). This supports all-thread time-sampling mode and output-after-stop, not allocation, call-count, per-thread or wall-percentage claims.

The private wrapper streams raw count/name rows only after stop, preserves SML-escaped names and raw ordering, and emits begin/end with a final flush. Raw sample counts, UNKNOWN and overlapping GC rows must remain unassigned/unfiltered in the later analyzer; no normalized percentage denominator is justified yet.

Private bridge inversion removes only hhRestoreSampling.run around the existing after-command action thunk and restores the approved M011 bridge exactly. The role below its first loadPath line is byte-exact M011. In the selected candidate arm the action consists only of public H.hh_learning_load followed by assignment of its result. Imports/setup occur before, ranking/projection after; scheduler and observed authority-command dispatch remain outside the sampling thunk. Producer/save actions exist in unselected role branches and must remain unselected by the complete command recipe.

Ordered actual helper→wrapper→private bridge→role consumption and unchanged candidate69940ca5079e4769ea220b486ec00c30f16a84aa65576d53143825bf7f25c738/fixedM semantic checks will be verified from the full frozen preparation. No D/IO/holyHammer source clone or product edit is necessary for this boundary.
