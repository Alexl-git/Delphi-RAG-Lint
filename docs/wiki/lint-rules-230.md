# Lint rules added in 2.3: five rules, all OFF

Five lint rules that read the syntax tree and report only what they can prove; when a pattern is not a plain literal or a
plain name chain, they stay silent. None needs an index (`--db`). All five are **OFF** by default, and none has an
automatic fix: the right correction depends on what the code was meant to do.

```
drag-lint lint <unit.pas> --rule regex-class-suspicious-range
drag-lint lint-all --db <project.sqlite> --rule format-specifier-invalid,screen-cursor-not-restored
```

| Rule | Severity | Default | CWE | Fix |
|---|---|---|---|---|
| `regex-class-suspicious-range` | warning | **OFF** | - | no |
| `epsilon-too-small` | warning | **OFF** | - | no |
| `format-specifier-invalid` | error | **OFF** | CWE-686 | no |
| `credential-compared-to-literal` | warning | **OFF** | CWE-798 | no |
| `screen-cursor-not-restored` | warning | **OFF** | CWE-459 | no |

Why OFF: a rule goes ON only after a sample of its hits shows a true-positive share high enough for the default set.
The numbers below are what was measured when each rule was written; four of the five found too few sites to sample, and
`regex-class-suspicious-range` and `epsilon-too-small` were set OFF by the owner without a sample. Turn them on for new
code, or with `--rule`. The nil-test rule of the same release, `nil-test-does-not-leave`, is on the page
`text-and-nil-rules`.

## regex-class-suspicious-range

```
TRegEx.IsMatch(S, '^[A-z]+$');   // also matches [ \ ] ^ _ and the backtick
```

A character-class range in a pure string-literal pattern of `TRegEx.Create`, `IsMatch`, `Match`, `Matches`, `Replace`
or `Split` whose ends are of different kinds: `[A-z]`, `[a-Z]`, `[0-z]` (letter case or digit and letter mixed), or
`[+-.]` (punctuation to punctuation). Such a range silently takes the punctuation that lies between its ends in the
character table.

Silent: `[!-~]`, a range with an escaped end, a `-` first or last in the class (a literal dash), and any pattern that is
not one literal string. A pattern the regex engine refuses to compile is `invalid-regex-literal`.

Sample: none. No sample of 20 sites was taken (owner ruling at the 2.3 freeze); the fixture area `v230regexeps23` pins the
shapes (4 of 4 green for the two rules).

## epsilon-too-small

```
if Abs(A - B) < MinDouble then ...   // the difference is never that small
```

`Abs(A - B) < E`, `<=`, or the mirrored `E > Abs(A - B)` and `>=`, where `E` is `MinDouble`, `MinSingle`, `MinExtended`
or a literal at or below `1E-300`. The comparison is never true for two values that really differ, and for equal values
`A = B` says it better. Use an epsilon sized to the data (for example `1E-9`) or `SameValue(A, B, Eps)`.

Silent when `E` is a named constant, a variable or any literal above `1E-300`.

Sample: none (same ruling as above).

## format-specifier-invalid

```
Format('100% of %s', [S]);  // gives '100': the rest is lost, without an error
Format('%s: 100%', [S]);    // the last % is lost
Format('%q items', [N]);    // EConvertError at run time
Format('100%% of %s', [S]); // right
```

A `%` in a format text that begins no conversion. What stands behind it decides what happens, and the message says which it is
(tried in Delphi 13, Win32 and Win64, with every character of the basic plane):

| Behind the `%` | Example | What Format does |
|---|---|---|
| a character that is no letter and no digit | `100% of %s`, `100%, %s`, a line break | ends the text there, **without an error** |
| nothing: the text ends | `100%`, `%5`, `%-` | drops the `%` and what follows it, without an error |
| a letter that is no conversion | `%q`, `%i`, `LIKE '%A%'` | raises `EConvertError` |
| `%` | `100%%` | writes one `%` |

An index, a minus sign, a width or a precision before that character changes nothing: `%5 s` and `%0:%` cut the text too. Valid are `%s`, `%1:d`,
`%:s` (index 0), `%-10s`, `%5.2f`, `%.d` (precision 0) and `%*.*f`.

Read are `Format`, `WideFormat`, `FmtStr`, `EFoo.CreateFmt`, and since 2.18 `string.Format`, `SysUtils.Format`, `CreateFmtHelp` and `AppendFormat` of a string
builder. The text is a literal; since 2.18 also a constant or a `resourcestring` (needs an index), or several of these joined by `+`.

Not found: `100%sure` with a text as its argument, because `%s` is a valid conversion there. The number and the types of the arguments are checked by
`format-argument-count` and `format-specifier-type-mismatch`.

Measured with 2.18: 3 hits in the indexes of 22 code bases, all read, all true: a humidity shown without its percent sign, a percent value in an edit control,
and a window title that loses its closing bracket (`'(Zoom: %d%)'`). All three cut without an error. With fewer than 20 hits there is no sample, so the rule stays OFF.

## credential-compared-to-literal

```
if edPassword.Text = 'admin123' then ...      // the secret ships in the exe
if SameText(Pwd, 'letmein') then ...
```

A name that looks like a secret (`password`, `passwd`, `pwd`, `secret`, `apikey`, a qualified `...token`, PIN as a whole
word) compared with `=` or `<>` to a non-empty string literal. Anyone with the exe knows the secret. Compare a salted
hash read from configuration or a secret store. It is the comparison companion of `hardcoded-credential`, which reports
assignments and constants with the same name vocabulary.

Silent: a comparison with `''` (a presence test), a `$(...)` macro or a `...` placeholder, the bare word `token` (a lexical
token), `Spin` / `Mapping` / `Pinned` (PIN is a whole word only), display members such as `PasswordChar`, `...Hint`,
`...Caption`, and an operand that is a call: `MD5(edPassword.Text) = '...'` compares a hash.

Measured: no real true-positive site in the measured corpora; 4 of 4 fixture checks green (the first was RED), so there is no
sample to rate.

## screen-cursor-not-restored

```
Screen.Cursor:= crHourGlass;
Load;                         // an exception or Exit leaves the hourglass on
Screen.Cursor:= crDefault;
```

`Screen.Cursor:= crHourGlass` (also `crSQLWait`, `crAppStart`) that no `try..finally` restores. Silent when a `try` that
follows in the same statement list has a `finally` assigning `Screen.Cursor` (with no `Exit` or `raise` between the two),
or when the assignment sits inside such a `try`. A cursor guard (an interface that restores on release) assigns nothing
and is never reported.

Measured: 17 hits in the JVCL and two application trees (busy-cursor code); two were checked by hand and both were true. With fewer
than 20 hits there is no sample, so the rule stays OFF.

## Sample table

| Rule | Sites found | Rated | True hits | Verdict |
|---|---|---|---|---|
| `regex-class-suspicious-range` | not sampled | - | - | OFF (owner ruling) |
| `epsilon-too-small` | not sampled | - | - | OFF (owner ruling) |
| `format-specifier-invalid` | 3 in 22 code bases | 3 | 3 | OFF (under 20 sites) |
| `credential-compared-to-literal` | 0 real sites | 0 | - | OFF |
| `screen-cursor-not-restored` | 17 | 2 | 2 | OFF (under 20 sites) |
