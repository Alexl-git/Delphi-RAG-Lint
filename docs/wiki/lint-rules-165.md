# Lint rules new in 1.65

1.65 adds 33 lint rules to the catalog. Rules that are ON by default were measured on copies of a large client application, YADF and a data loader before release: none of them reported anything there. Rules that are OFF need `--enable <id>` or `"enabled"` in drag-lint-lint.json. `drag-lint rules --json` is the authoritative list.

## Bug patterns (research wave, RC-A .. RC-D)

| rule | default | reports | fix |
|---|---|---|---|
| fillchar-args-swapped | ON | `FillChar(Buf, 0, SizeOf(Buf))` -- count and fill value swapped (CWE-665) | risky |
| memory-op-count-exceeds-buffer | ON | Move / FillChar with a count larger than the known destination size (CWE-787); where the bytes come from does not matter (2.9: `Move(Items[0], Header, 32)`) | |
| loop-var-too-narrow | ON | `for b := 0 to List.Count - 1` with a Byte / ShortInt / Word counter (CWE-197) | risky: widen to Integer |
| sql-add-without-clear | OFF | `Q.SQL.Add(..)` then Open with no `SQL.Clear` first | |
| thread-configured-after-start | ON | `T := TWorker.Create(False); T.Data := D;` -- the thread already runs (CWE-362) | |
| thread-start-in-constructor | ON | `Start` / `Resume` inside a TThread constructor (AfterConstruction starts it) | |
| waitfor-synchronize-deadlock | OFF | a wait for a thread whose Execute reaches Synchronize, where nothing serves it (CWE-833): `WaitForSingleObject(T.Handle, INFINITE)` on the main thread, or `T.WaitFor` in a worker that holds a lock the main thread waits for; lint-all only. Corrected in 2.8, see below | |
| assign-override-unsafe-cast | ON | an `Assign(Source: TPersistent)` override with a hard cast and no `is` test or inherited fallback (CWE-704) | |
| compare-result-equals-literal | ON | `CompareStr(A, B) = 1` -- the result is only guaranteed to be < 0, 0 or > 0 | risky |
| waitfor-result-ignored | ON | `Event.WaitFor(Timeout)` as a bare statement (CWE-252) | |
| loop-index-exceeds-static-array | ON | `for I := 0 to 10 do A[I]` past the declared bounds of a same-unit static array (CWE-129). Since 2.12 an `if` that compares the counter (`if (X >= 32) and (X <= 254) then`) guards the access | |
| setfocus-in-formcreate | ON | `SetFocus` in the handler the DFM binds as the form's OnCreate | risky: `ActiveControl := X` |
| shift-count-out-of-range | ON | `X shl 32` on a 32-bit operand, `shl 64` on Int64 (CWE-1335) | |
| sizeof-managed-type | ON | `SizeOf(S)` of a string / dynamic array / interface used as a byte count (CWE-467) | |

`ignored-must-use-result` also covers TryStrToCurr / UInt / UInt64 / Bool / Time, TryEncodeDate / Time, qualified Locate / FindKey / FindField and TDictionary.TryGetValue.

**`waitfor-synchronize-deadlock`, corrected in 2.8.** Until 2.7 the rule reported `T.WaitFor` and `T.Free` on the main thread. That was wrong: in the Delphi 13 run-time library `TThread.WaitFor`, called on the main thread, runs waiting `Synchronize` calls and sent messages while it waits, and `Free` waits the same way. `WaitForSingleObject` on the handle does neither. On any other thread `WaitFor` serves nothing, so it hangs when the thread it waits for needs the main thread and the main thread waits for a lock the caller holds. See [main-thread-deadlock](main-thread-deadlock) for how both sides are proven; when both rules run, a wait for a handle is reported once, by `main-thread-deadlock`.

## Security and flow (S2a, S2b)

| rule | default | reports |
|---|---|---|
| secret-literal-value | ON | a password / key / token literal in a .pas file (CWE-798) |
| catch-all-not-handled | OFF | `on E: Exception do` that neither logs, re-raises nor reports (CWE-396) |
| division-by-zero-flow | OFF | `X / V`, `X div V`, `X mod V` where a `V := 0` reaches the division on some path (CWE-369) |

## Enumerations (ENUMRULES)

| rule | default | reports |
|---|---|---|
| enum-raw-literal | OFF | an enum turned into a char and compared with a char literal, or cast from `Ord('A')` |
| enum-explicit-values-no-rtti | OFF | an enum with explicit, non-natural values (no RTTI: GetEnumName, published properties) |
| const-group-enum | OFF | an integer type alias with 3+ gapless consts -- an enum in disguise |

## Field repository (R3a, R3b)

All OFF, project-wide, silent without a field repository: repo-derived-field-editable, repo-handler-orphan, repo-key-field-drift, repo-generator-drift, repo-enum-drift, repo-displayformat-drift, repo-visible-drift, repo-field-unused, repo-constraint-without-message. See [repo-lint-rules](repo-lint-rules).

## Dependency injection (D3a, D3b)

di-captive-dependency, di-resolve-in-hot-handler, di-register-after-build, di-build-missing: see [di-container-rules](di-container-rules).
