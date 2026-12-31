# Lint rules new in 1.66 (RC-E, R4, R5)

Seventeen rules arrived in 1.66. Every one is listed by `drag-lint rules --json` and explained by
`drag-lint explain <rule-id>`. Rules marked OFF run only when named (`--rule <id>`, `--enable <id>`, or
`"enabled": [...]` in the lint config).

```
drag-lint lint <unit.pas> --rule <id>                      per-file rules
drag-lint lint-all --db <project.sqlite> --rule <id>       project-wide rules (and every per-file rule over the project)
```

## Research rules -- OFF (raise-in-except-without-inner ON since 1.67)

| rule | category | severity | CWE | what it reports |
|---|---|---|---|---|
| `hardcoded-crypto-key` | security | warning | CWE-321 | a literal or const-literal key: HMAC key argument (THashSHA2 / MD5 / SHA1.GetHMAC), TDCP_* Init / InitStr, TIdHMAC*.Key := |
| `raise-in-except-without-inner` | bug-patterns | hint | - | `raise <ctor>(.. E.Message ..)` inside `on E: T do` that drops E (use Exception.RaiseOuterException) |
| `regex-redos-literal` | security | warning | CWE-1333 | a literal TRegEx / TPerlRegEx pattern whose unbounded group can split the same text into iterations two ways -- an inner repetition that can also take the rest of the body and the next iteration's start `(a+)+`, `(\w+\s?)*`, `((a+)a)+` -- or a repeated duplicate alternative `(a\|a)*`. A group fenced by a character its repetitions cannot take, `(\.\w+)*`, is linear and silent (1.67) |
| `double-checked-locking` | bug-patterns | warning | CWE-609 | `if F = nil then <lock>; if F = nil then F := ..Create` on a field / global (CompareExchange and [volatile] exempt) |
| `stream-position-not-reset` | bug-patterns | warning | - | a local TMemoryStream / TStringStream / TBytesStream written and then read without Position := / Seek / Clear |
| `task-captures-modified-local` | bug-patterns | warning | CWE-362 | an anonymous method given to TTask / TThread.Queue / TParallel.For uses a local that is assigned after the dispatch |
| `oncalcfields-sets-datafield` | firedac | warning | - | an OnCalcFields handler assigns a persistent data field (reads the .dfm beside the unit) |
| `onchange-assigns-own-control` | bug-patterns | warning | - | an OnChange-style handler assigns its own control without a compare-first guard (reads the .dfm beside the unit) |

Each rule is tested on a fixture with a hit and a non-hit. `stream-position-not-reset` has a manual-only,
risky fixer (`lint --fix --fix-rule stream-position-not-reset`).

## Rule reserve

| rule | category | severity | default | scope | what it reports |
|---|---|---|---|---|---|
| `di-per-thread-in-task` | dependency-injection | warning | ON | project | a Resolve of a singleton-per-thread interface inside a TTask.Run / Future / CreateAnonymousThread / TParallel.For closure |
| `di-registered-never-resolved` | dependency-injection | hint | OFF | project | a registration nothing resolves or injects (silent with a generic Resolve&lt;I&gt;) |
| `nested-try-depth` | complexity | hint | ON | file | the 4th nested try. Since 2.17 resources in a row (create, at most one more statement, `try` .. `finally` as the last statement, and so on) are silent whatever their number; a try that breaks the row is reported from the 4th level |
| `unused-label` | dead-code | hint | ON | file | a label no goto jumps to. Since 2.12 a `goto` in a conditional branch that this build leaves out counts, too |
| `negated-condition-with-else` | style | hint | OFF since 2.12 | file | `if not X then A else B` with one plain negation and a non-if else |
| `rsa-key-too-short` | security | warning | ON | file | an RSA key size below 2048 (CWE-326) |
| `fixed-cipher-iv` | security | warning | ON | file | a constant initialisation vector (CWE-329) |
| `cookie-without-secure` | security | warning | ON | file | a cookie created without Secure / HttpOnly (CWE-614, CWE-1004); a cookie that a client received (`AddServerCookie`) is not one |

`negated-condition-with-else` has an autofix since 2.12: `if not C then A else B` becomes `if C then B else A`. A branch moves with
its comments, the semicolon stays at the end, `not (A and B)` loses its parentheses, and of `not not C` only the two words go. All
statements of a file are rewritten in one run, also one inside another. The fix is certain where the condition is a Boolean
([autofix tiers](autofix-tiers.md)); for a Variant it needs `--fix-rule negated-condition-with-else`. Not fixed, with the reason on stderr:

- `not` covers only the left operand (`not A = B`);
- a compiler directive in the statement, or an empty branch;
- a comment whose branch is not clear: on a line of its own before `else`, or behind the `end` before it;
- the else branch ends in an `if` without `else`: the `else` would belong to that one;
- a branch that starts with a label.

The two DI rules are also on the [di-container-rules](di-container-rules.md) page. Measured on copies
of a large application's server and client indexes: the ON rules found 0.

## Variant records

| rule | category | severity | default | what it reports |
|---|---|---|---|---|
| `variant-record-punning` | bug-patterns | warning | OFF | a variant-part field read through the receiver that last wrote another branch of the same variant part (CWE-843) |

Details: [v166-variant-record-punning](v166-variant-record-punning.md).