# TASK_23 handoff — live public hammer integration

## Result

TASK23 routes `hh_goal` through a captured HolyHammer session inventory and
retained learning generation while preserving the existing public tactic and
TacticToe call shapes. Public learning controls, status, and wait forwarding
are exported from `holyHammer`.

## Interfaces and behavior

- Captured selector contexts retain hashed captured features, qualified
  namespace theorem names, captured statures, dependency rows, and explicit
  candidate pools.
- Public ranking and export paths check source and retained-generation
  freshness before using theorem names; explicit paths validate their input
  theorem data as well.
- `hh_goal` captures one service context and lazily computes rankings after
  freshness validation. Existing ATP reconstruction and TacticToe name
  filtering remain intact.
- Public service startup and heap lifecycle handling are serialized and keep
  unmanaged wrappers reachable across save/restore.

## Validation

The final Linux sanity build and HolyHammer selftest are the required checks;
macOS persistence tests were dropped by decision. Static whitespace checks and
the independent review are clean. The public selftest covers qualified
namespace candidates, pool confinement, freshness, and stale-context
rejection.
