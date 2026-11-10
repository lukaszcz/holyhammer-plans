Per-field stream framing reuses the admitted-arena native bounds already
proved for goal_walk (goal-int-framing-001/PROOF.md). Wire limit285212672
bounds each atom frame by285212682. Existing successful field reservation
bounds arity by349521; local IDs<4194304 need <=9 framed bytes. Thus any
node is at most2*285212682+349521*9+3=573571056, below31-bit1073741823.
Other constructors have only two atom fields and one numeric field, or two
numeric fields. Arbitrary Bound integers affect decimal width only. Every
stream field is read from the same complete program already checked by
this call's goal_walk; number decimal_width_step and every callback remain
unchanged. Native amount checks occur at exactly the old output_size sites.

Each checked node amount is <=L=134217728. Its frame is <=L+10; nodes sum
uses subtraction guard and saturates atL+1, below31-bit bounds. Saturation
never skips a node/step/check and fails only at the old actual_nodes check.
All successful sizes, outputs, error positions, hypothesis/overall generic
sequence_size calls and completion/publication order remain unchanged.
The existing stream fixture compares old packed bytes/debits, constructor
boundaries, pressure, work/IRQ cuts, admission and fault retry. Scalar
native bound/saturation tests remain applicable; stream cannot newly reach
aggregate over-limit after its same-call immutable goal_walk succeeded.
