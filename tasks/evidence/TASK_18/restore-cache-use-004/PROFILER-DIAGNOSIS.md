# M004 profiler liveness — read-only

Official matching-release PolyML5.9.2 FinalPolyML.sml2058–2077 invokes
systemProfile1 BEFORE the supplied restore function, then disables/reports
on success or exception. profiling.cpp463–550 serializes that call through
MakeRootRequest; Perform runs after all ML threads pause, sets global mode
and starts sampling. It does not explicitly join application workers.
processes.cpp1837–1869 interrupts registered threads into the runtime and
starts1ms virtual timers; MakeRootRequest912–940 waits for the root request.
Stop/report scans permanent/code spaces (profiling.cpp274–287); this scan is
not part of the ProfileTime start branch. Default mode is process-wide;
only ProfileTimeThisThread sets a thread filter (profiling.cpp529–548).

The profile is silent until the wrapped call ends, so absent output alone
cannot distinguish startup, restore-body blocking or reporting. Root's host
observation of all5 threads in futex waits at318s, low cumulativeCPU and an
unchanged1163-byte log supports lack of progress, not slow candidate work.
No live native stack or exact waiting mutex was captured here; therefore no
specific deadlock mechanism is established. Matching release source has
ordinary nonrecursive mutexes and profiler-root serialization, but these
facts are not a proof of the actual blocked call site.

Root's identity-checked abort is a bounded resource decision supported by
that host evidence. Preserve M004 raw/control/exit/interruption evidence;
restore stages, cache counters and latency remain UNOBSERVED. The same-source
M005 observer without the built-in profiler is a justified diagnostic control
change, not a candidate performance failure or unchanged formal-gate retry.
No HOL process/probe, profile retry, source edit or running-input mutation was
performed by this reviewer. Seven exact official source files and URLs/hashes
are retained under profiler-source, including original copyright notices.
