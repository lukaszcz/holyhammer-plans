# TASK_21 independent review

## Result

Approved after one lifecycle finding was fixed. The final source review found
no remaining defects.

## Finding and resolution

- R21-1: `close_service_registry` could wait forever when a callback admitted
  through `with_notification_gate` called `Portable.save_heap` on the same
  thread. The admission now records owners and rejects that export before the
  active-count wait; the lifecycle after-save path reopens the admission.
  A selftest covers rejection, prevents raw export, and verifies the service
  remains usable.

The review also confirmed nested service admission remains valid, successful
exports drain owners before raw save, and the writer/runtime teardown and
fresh-load paths satisfy the TASK21 acceptance criteria.
