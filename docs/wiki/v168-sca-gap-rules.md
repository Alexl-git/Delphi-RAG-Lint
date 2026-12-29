# Encoding, parameter-name and inherited-call rules (1.68)

Four lint rules that close gaps found by comparing drag-lint with the StaticCodeAnalyser rule list, plus one bug fix
in `invisible-char`. Each was proven missing first: a probe unit linted with every rule id gave no finding.

```
drag-lint lint <unit.pas> --rule <id>
drag-lint lint <unit.pas> --enable source-non-ascii --rule source-non-ascii
drag-lint lint <unit.pas> --rule param-name-mismatch --fix --fix-rule param-name-mismatch --apply --project <App.dproj>
drag-lint lint-all --db <project.sqlite> --rule <id>
```

| rule | category | severity | default | fix |
|---|---|---|---|---|
| `source-utf8-without-bom` | bug-patterns | warning | ON | no |
| `source-non-ascii` | policy | hint | OFF | no |
| `param-name-mismatch` | documentation | hint | ON | yes |
| `inherited-called-twice` | bug-patterns | warning | ON | no |

## source-utf8-without-bom

dcc reads a unit that has no byte order mark in the system ANSI code page. A unit saved as UTF-8 without a BOM
therefore compiles a literal holding u-umlaut (bytes C3 BC) as two cp1252 characters (mojibake), without a message.

Reported once per file, at the first non-ASCII character that sits in code or in a string literal, when the file has
no byte order mark, its bytes are well-formed UTF-8 and it has no `{$CODEPAGE UTF8}` / `{$CODEPAGE 65001}`.
Silent: a file with a UTF-8 or UTF-16 BOM, a cp1252 (ANSI) file, non-ASCII text that sits only in comments, a .dfm.
Not seen: a project built with the `-codepage:65001` compiler switch; disable the rule in its lint config.

Fix by hand: save the unit as UTF-8 with BOM, or compile the project with the option `--codepage:65001` (`DCC_CodePage` in the
`.dproj`; then disable the rule for that project). Free Pascal also takes `{$CODEPAGE UTF8}` at the top of the unit; the Delphi
compiler refuses that directive (E1030, measured with dcc64 37).

## source-non-ascii

A policy rule for code bases that keep every source 7-bit ASCII. OFF by default. One finding per line (at its first
non-ASCII character) of a .pas or its text .dfm, at most 100 per file, and one at 1:1 when the file starts with a
byte order mark (UTF-8 or UTF-16). A binary .dfm is read as its text (2.7).

## param-name-mismatch

```pascal
type
  TChild = class
    procedure Calc(pLeft, pRight: Integer);
  end;

procedure TChild.Calc(pA, pB: Integer);   // reported twice: pA / pLeft, pB / pRight
```

dcc accepts different names; Help Insight, code completion and the `<param name="">` doc comments show the declared
ones, so the body and its documentation drift apart. The implementation is paired with its declaration by qualified
name (class path, generic arguments ignored), parameter count, and each parameter's modifier and type; an overload is
picked by its parameter types. Silent: a header that omits its parameter list, a difference in letter case only, an
overload set the types cannot tell apart, a routine with no declaration in the unit.

The fix renames the implementation parameter to the declared name, in the header and at every use in the body (not
`X.Name` member accesses). It declines when the declared name already occurs as an identifier in the routine (it
would shadow a field, property, local or global), when the routine holds a `with` statement or an `asm` block, or
when a nested routine names the old name. The rewritten unit goes through the compile gate before it is kept.

## inherited-called-twice

```pascal
procedure TChild.Run(pValue: Integer);
begin
  inherited;
  Writeln(pValue + 1);
  inherited Run(pValue);   // reported: TBase.Run runs twice
end;
```

Since 2.12 a property name inside `with inherited ... do` and two calls with different arguments are left out.

Two statement calls of the same ancestor routine (a bare `inherited` counts as the method's own name) on one path of
a method. Silent when the calls sit in different arms of an if / case / try..except, when either sits in a loop, a
nested routine or an anonymous method, when the earlier call is in a conditional branch that leaves the routine
(`Exit`, `raise`, `Break`, `Continue`, `Abort`), and for an inherited call inside an expression (`inherited Count +
inherited Count` reads a function twice by design).

## invisible-char: UTF-16 files

A UTF-16 LE or BE unit was reported with `invisible-char U+FEFF` at 1:1: the decoder kept the byte order mark as a
character. The mark is now dropped before the scan, as the UTF-8 BOM always was; a real U+FEFF or U+200B further in
the text is still reported.

## Not added: raise-outside-except

A bare `raise;` outside an except handler is compile error E2145 in dcc64 37.0 ("Re-raising an exception only
allowed in exception handler"), also in a helper routine that is only called from handlers. A rule would only repeat
the compiler, so there is none.

## ParamByName in a loop

`field-by-name-in-loop` reports `ParamByName` in a loop by default since 1.68 (it was an opt-in option);`
`"thresholds": {"field-by-name-in-loop.param_by_name": 0}` switches that part off (see [v154-sql-rules](v154-sql-rules)).

## What the rules add over the compiler

dcc64 37.0 with all warnings and hints compiles the BOM-less UTF-8 literal, the renamed parameters and the double
inherited call without a message.

## Measured

Scratch copies of two project indexes, 2026-12-09, `lint-all --rule` with the six ids and `source-non-ascii` enabled:

| corpus | source-utf8-without-bom | source-non-ascii (OFF) | param-name-mismatch | inherited-called-twice | ParamByName in a loop |
|---|---|---|---|---|---|
| desktop application | 0 | 0 | 0 | 0 | 0 |
| server project | 0 | 1 | 0 | 0 | 10 |

The ten ParamByName findings are per-row parameter lookups in long write loops (each judged a real hint).
