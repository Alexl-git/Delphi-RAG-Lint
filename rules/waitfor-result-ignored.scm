; Event.WaitFor(<timeout>) used as a bare statement: the TWaitResult is the only report of a timeout (wrTimeout),
; an abandoned mutex or an error, and the statement throws it away, so the code runs on as if the event was signalled
; (CWE-252). Receiver typed as a System.SyncObjs wait object (declared-type? answers False for an unknown receiver
; = silent). Silent: an INFINITE timeout (cannot time out), TThread.WaitFor (no argument, a different routine), a
; result that is tested or stored (then it is not a bare statement).
((statement
   (exprCall
     entity: (exprDot lhs: (identifier) @o rhs: (identifier) @m)
     args: (exprArgs (_) @t)) @warn)
 (#eq? @m "WaitFor")
 (#declared-type? @o "(?i)^(System\\.SyncObjs\\.)?T(Event|SimpleEvent|Semaphore|Mutex|LightweightEvent|LightweightSemaphore|CountdownEvent|SpinWait|HandleObject|Synchro\\w*)$")
 (#not-match? @t "(?i)^INFINITE$")
 ; FPFIX25-9: a WaitFor(interval) INSIDE a while / repeat loop paces the loop (the loop condition or the
 ; next statement re-tests the exit flag); only a one-shot WaitFor outside a loop discards a needed result.
 (#not-in? @warn "while")
 (#not-in? @warn "repeat"))