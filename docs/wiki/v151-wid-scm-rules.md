# Wider scm rules and three new fixers (1.51)

Six built-in rules read more of the source in 1.51, and three rules gained an autofix.

## Wider rules
* `large-magic-number` no longer fires on a string code page (`AnsiString(1252)`), a numeric label or `goto` target, or an array bound (`array[1..28] of Byte`).
* `deprecated-rtl-function` also reports `Resume` / `Suspend` on a thread-named receiver. (Until 2.7 it named `GetWindowLong` and its relatives too; Delphi binds them to the `*Ptr` functions on Win64, so 2.8 does not.)
* `locale-sensitive-conversion` also reports `Format('%f', [X])` (and `%e %g %n %m` with a non-zero precision) without a `TFormatSettings`. Since 2.7 the conversion calls are found in any letter case and with the unit name in front (`System.SysUtils.DateToStr(D)`).
* `hardcoded-credential` also reports a property assignment such as `Params.Password := 'x'`.
* `sql-update-delete-without-where` also reports an UPDATE / DELETE built from concatenated literals only. Since 2.9 it and `sql-select-star` read `Lines.Text := '...'` too when `Lines` is declared as `TStrings` or `TStringList`, for a literal that is a whole statement.
* `bare-except` also reports the `else` behind the `on` handlers when it neither raises nor shows the exception, and `empty-except` an `else` without a statement (2.9). The automatic fix leaves both alone. Since 2.18 `empty-except` is silent where `try-except-swallowed` is: a `try` that only calls `RaiseException` to give the thread a name in the debugger, and a clean-up (`Free`, `Close`, `CloseHandle`) inside the except part of another `try`.
* `classname-string-compare` also reports `ClassNameIs('TFoo')`, a bare `ClassName` and a literal on the left.
* `division-by-zero-literal` also reports `$0` and `00`.

## 1.51.1
* `division-by-zero-literal` is float-only: `X / 0` and `X / 0.0` are reported; `div 0` / `mod 0` are dcc E2098 compile errors and are not.
* `large-magic-number` also exempts case labels, enum ordinals in a type declaration, `dispid N`, array subscripts (`Params[3]`, `Fields[2]`) and the first argument of `Reg(<int>, 'NAME')`.
* `inherited-bare` is not reported in Destroy / Assign / AssignTo or as the `if not (X is T) then inherited else` fallback.

## New fixers
```
drag-lint lint --in <file.pas> --fix --fix-rule empty-finally --apply
drag-lint lint --in <file.pas> --fix --fix-rule format-string-not-formatted --apply
drag-lint lint --in <file.pas> --fix --fix-rule shared-marker-legacy-shape --apply   (risky, opt-in)
```
`empty-finally` unwraps an aligned `try ... finally end;`. `format-string-not-formatted` turns `Format('text', [])` into `'text'`. `shared-marker-legacy-shape` rewrites `// note // dl:shared A` to `// dl:shared A // note`; it cannot tell that from prose, so it is opt-in.
