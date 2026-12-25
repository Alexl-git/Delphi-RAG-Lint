; A loop with an empty body is almost always a bug: a stray ';' detached the
; intended body ('while C do ;' then the real code runs once, unguarded), or it
; is a busy-wait that should sleep/yield instead of spinning the CPU.
; while/for: 'do' is the loop's last child (no body follows).
((while (kDo) @warn .))
((for (kDo) @warn .))
; 2.7 CLAIMS27-A: 'do begin end;' is the same empty body. A comment inside the block is a named child,
; so a block that says why it is empty stays silent.
; 2.7 CLAIMS27-B: while Next(X) do begin end puts the work into the condition, as the repeat case below: silent.
((while condition: (_) @cond (kDo) @warn . (block (kBegin) . (kEnd)))
 (#not-match? @cond "[A-Za-z0-9_]\\("))
((for (kDo) @warn . (block (kBegin) . (kEnd))))
; repeat: 'repeat' is immediately followed by 'until' (no statements between).
; 2.1 TAILS21A: ONLY when the condition calls nothing. `repeat until X` with no
; statements between cannot come from a stray ';' -- it is always written on
; purpose -- and `repeat until not Drain(False)` puts the work IN the condition:
; each pass calls Drain, the loop ends when it has nothing left. That is a
; draining loop, not a spin. A condition with no call (`repeat until GDone`)
; reads state nothing in the loop changes: a real busy-wait, still reported.
; "A call" is an identifier followed directly by '(' -- a parameterless call
; written without parentheses keeps the finding (missed exemption, never a
; hidden spin).
((repeat (kRepeat) @warn . (kUntil) . (_) @cond)
 (#not-match? @cond "[A-Za-z0-9_]\\("))
