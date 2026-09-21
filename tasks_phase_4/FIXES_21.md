# TASK_21 review fixes

## R21-1 — same-thread heap-export deadlock

Admission now records each admitting thread. A lifecycle close marks the
admission closed and rejects a heap export issued by the current admitted
thread before waiting for `active = 0`. Owner entries are removed on every
release, so nested service calls continue to work. The new acceptance check
exercises `with_notification_gate` around `Portable.with_heap_save`, confirms
that raw export does not run, and verifies the service remains usable after
the rejection.
