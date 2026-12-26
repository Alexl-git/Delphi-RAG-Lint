; A bare 'except' block (no 'on E: ... do' clause) catches EVERY exception,
; including EOutOfMemory, EStackOverflow and hardware faults -- almost never
; what you want. Detected structurally: the except section is plain 'statements'
; (field 'except:') rather than an 'exceptionHandler'. (An empty except is
; covered separately by 'empty-except'.)
;
; @warn is on the 'except' KEYWORD, not on the statements it guards. That is
; deliberate and it is what every sibling rule in this family already does --
; empty-except (kExcept), empty-finally (kFinally), empty-on-handler (kDo),
; empty-conditional (kThen/kElse), empty-loop-body (kDo/kRepeat). This rule was
; the lone outlier.
;
; It is load-bearing, not cosmetic: the reported line is where a reviewer must
; write an accountable 'dl:ok bare-except' marker. Anchored on the statements,
; the marker had to go on the FIRST STATEMENT of the handler -- not on the
; construct the rule is about, and nowhere at all when the handler is empty --
; so the obvious placement silently failed AND was then reported as an unused
; marker. The design spec (docs/superpowers/specs/2026-08-12-reviewed-marker-design.md)
; and this rule's own unit header both show the marker on the 'except' line;
; only the query disagreed.
; NO '.' ANCHOR between kExcept and the statements, deliberately. It looks
; tighter and it silently breaks the whole feature: the marker this rule exists
; to accept is written as a TRAILING COMMENT on the `except` line, which sits
; between the two nodes and defeats immediate-adjacency. The rule then stops
; firing the moment a marker is added -- so the marker silences the rule instead
; of accounting for it, and `review-marker-unused` turns around and tells the
; reviewer to delete it. That is the same no-exit loop COMMENT_SENSITIVE exists
; to break (see DRagLint.CLI.pas), and it is why bare-except must NOT become a
; member of that list. Measured 2026-08-16: with the anchor the prose test's
; suppression arm fails; without it, it passes.
;
; SLZ-RULE1 2026-11-19: a handler whose LAST statement is a bare `raise`
; swallows nothing -- `except FConn.Rollback; raise; end` is cleanup-then-
; propagate, the idiom a bare except exists for (Storage.SQLite.pas:8464;
; 15 of 86 self-LoopZero findings). The trailing `.` anchors @last to the last
; named child of the handler's statements; it does not touch the kExcept side.
; 2.8: the anchor also took an assignment before the raise (`FOpen := False; raise;` was reported), so the tree is asked instead.
;
; v161 FP-ORM3B ruling 2026-11-30: a handler that re-raises on a CONDITION
; (`except if not IgnoreErrors then raise; end;`, BASICSF.pas:6554; also the
; `else raise` and `then begin Log; raise; end` forms) is a deliberate
; propagate-or-ignore policy chosen by the caller, not a blind catch-all: every
; exception is routed through a decision, and `on E: Exception do` -- the only
; spelling the advice could lead to without changing what is caught -- would
; swallow exactly the same set. Silent. The @h predicate looks for a bare
; `raise` reached through `then` / `else` (directly or inside a begin block);
; a `then` behind `//` on its line does not count, so a re-raise that only
; survives in a comment still fires. Handlers that only log, or that fall back
; to a default with no raise anywhere, keep firing.
; Guard: tests\lint\v161_fporm3b_bare_except_cond.pas.
;
; v163 REV-MISC (REV-161 note, bare-except re-raise regex): the @h text is the
; raw handler source, comments and string literals included, so `{ then raise; }`,
; `(* then raise *)` and `'... then raise;'` used to silence the rule. The scan
; now steps OVER a whole string, { } and (* *) comment as one token (before the
; `then` / `else` on its line and inside the begin block), so a re-raise that
; only exists in such text cannot satisfy it; a `//` line inside the begin
; block is stepped over too, so a commented earlier line no longer hides a
; real re-raise. Limit: a { } / (* *) comment that OPENS on an earlier line is
; not tracked (the scan is per line before `then`).
; Guard: tests\lint\v163_revmisc_bare_except_hidden.pas.
((try
  (kExcept) @warn
  except: (statements) @h)
  (#not-harmless? @h "ends-in-raise")
  (#not-match? @h "(?im)^(?:[^/{'(\\n]|\\((?!\\*)|'[^'\\n]*'|\\{[^}\\n]*\\}|\\(\\*(?:(?!\\*\\)).)*\\*\\))*\\b(then|else)\\s+(begin\\b(?:[^/{'(]|//[^\\n]*|\\((?!\\*)|'[^'\\n]*'|\\{[^}]*\\}|\\(\\*[\\s\\S]*?\\*\\))*?)?raise\\s*(;|end\\b|$)")
  ; 2.8: handing the exception to the application's handler shows it, whatever its class
  (#not-match? @h "(?i)\\b(HandleException|ApplicationHandleException|ShowException)\\b")
  ; 2.8: a helper whose name says that it raises (RaiseLastOSError, IndyRaiseOuterException, HandleConversionException).
  (#not-match? @h "(?m)^(?:[^/{'\\n]|/(?!/))*?\\b(\\w*Raise(?!d(\\b|[A-Z]))\\w+|\\w+Raise|Handle\\w+Exception)\\b"))

; 2.9: the `else` behind the handlers catches the rest, whatever its class: `on E: EAbort do ..; else Log; end`. The node is asked,
; not the field: the grammar puts `except:` on the first part only. An empty else belongs to empty-except.
((try (exceptionElse (kElse) @warn) @h) @t
  ; behind on E: Exception do only objects of other classes are left
  (#not-match? @t "(?i)\\bon\\s+(\\w+\\s*:\\s*)?((System\\.)?SysUtils\\.)?Exception\\s+do\\b")
  (#not-harmless? @h "ends-in-raise")
  (#not-match? @h "(?im)^(?:[^/{'(\\n]|\\((?!\\*)|'[^'\\n]*'|\\{[^}\\n]*\\}|\\(\\*(?:(?!\\*\\)).)*\\*\\))*\\b(then|else)\\s+(begin\\b(?:[^/{'(]|//[^\\n]*|\\((?!\\*)|'[^'\\n]*'|\\{[^}]*\\}|\\(\\*[\\s\\S]*?\\*\\))*?)?raise\\s*(;|end\\b|$)")
  ; 2.8: handing the exception to the application's handler shows it, whatever its class
  (#not-match? @h "(?i)\\b(HandleException|ApplicationHandleException|ShowException)\\b")
  ; 2.8: a helper whose name says that it raises (RaiseLastOSError, IndyRaiseOuterException, HandleConversionException).
  (#not-match? @h "(?m)^(?:[^/{'\\n]|/(?!/))*?\\b(\\w*Raise(?!d(\\b|[A-Z]))\\w+|\\w+Raise|Handle\\w+Exception)\\b")
  ; it raises an exception of its own: nothing is lost
  (#not-match? @h "(?i)\\braise\\s+\\w[^;]*;?\\s*(end\\s*;?\\s*)?$")
  (#not-match? @h "(?i)^else[;\\s]*(begin[;\\s]*end[;\\s]*)?$"))
