# Rules about counts and borders

Since 2.13. Five rules without an autofix. Each of them reports a line that works with the usual data and fails with exactly one value: the last index, the long
text, the full list, the empty text, no entries at all. Run them alone:

```text
drag-lint lint-all --db App.sqlite --rule index-check-admits-count,buffer-length-in-bytes,move-one-element-too-many
```

A wrong and a right example of each rule: `drag-lint explain <id>`.

| Rule | Severity | Default | Reports |
|---|---|---|---|
| `index-check-admits-count` | warning | **ON** | `if I > L.Count then Exit;` before `L[I]` |
| `buffer-length-in-bytes` | warning | **ON** | `GetModuleFileName(0, Buf, SizeOf(Buf))` with an array of `Char` |
| `move-one-element-too-many` | warning | **ON** | `Move(A[I + 1], A[I], (Count - I) * SizeOf(..))` |
| `character-of-empty-string` | warning | OFF | `S[1] = '-'` when nothing before looks whether `S` is empty |
| `unsigned-loop-wraps-at-zero` | warning | OFF | `for I := 0 to Count - 1` with a `Cardinal` counter |

All of them run in `lint` and in `lint-all`, and need no index.

## index-check-admits-count

The last index is `Count - 1`. The rule takes `I > L.Count`, `I <= L.Count` and the turned forms, `Length` of a dynamic array, and the class's own `Count` or
`FCount` when the same condition also tests against 0. It reports only when the entry is read afterwards with the same index, in the part of the
code that the check lets through, and names that line.

Silent for a check that begins at 1, for texts, when the index or the list changes in between, when a second test handles `Count`, when the rest behind the index is tested (`SetLength(Data, Length(P) - I); if Length(Data) > 0
then`), and in a routine that adds
entries: there the count is a valid place.

## buffer-length-in-bytes

Windows counts characters, `SizeOf` counts bytes, and a `Char` has two bytes since Delphi 2009. The rule knows 42 routines of Windows and the RTL, among them
`GetModuleFileName`, `GetWindowText`, `DragQueryFile`, `GetLocaleInfo`, `StrPLCopy` and `StrLCopy`, their `W` forms, `SetString`, and the method `GetTextBuf`.

Silent for a buffer of `AnsiChar`, for `SizeOf(Buf) div SizeOf(Char)`, and for a project that is built with a Delphi before 2009.

## move-one-element-too-many

Behind entry `I` stand `Count - I - 1` entries. The rule reports `Count - I` when the count is lowered after the `Move`, or when it is the `Length` of the array
itself. Silent when the count was lowered before: then the number is right.

## character-of-empty-string

Reported are `S[1]` and `S[Length(S)]` of a local variable or parameter when the character is compared, assigned or classified. Silent when the routine
looked at the text before in any way (`S <> ''`, `Length(S)`, `Pos(.., S)`), gave it a value that is never empty, or only uses the address, as in `Move(S[1], ..)`. Silent for a parameter when every caller is known and passes a text
it tested or one that is never empty; see "Callers".

## unsigned-loop-wraps-at-zero

For no entries the end of the loop is -1, and in an unsigned type of 32 bits or more that is the largest value. Silent when the routine compared the number before the
loop, and for constants, sizes and static arrays. Silent for a parameter when every caller is known and passes a number above 0 or one it compared.

## Callers

The two rules above ask the project index who calls the routine. The finding stays when one caller passes an untested value, when nobody calls the routine, and
when a call can come from elsewhere: a virtual, published or exported routine, one used as a value, a public routine of a library or package. It also
stays when the routine changes the parameter first. Without `--db` no caller is known, so `lint` on a loose file reports more.

## Found in real code

Measured on 22 public code bases, the first and the third rule on eight more because they find seldom. Copies of one place count once.

| Rule | Places | Read | Right |
|---|---|---|---|
| `index-check-admits-count` | 15 in 9 code bases | all | 15 |
| `buffer-length-in-bytes` | 101 in 8 code bases | 22 in 7 | 22 |
| `move-one-element-too-many` | 19 in 4 code bases | all | 19 |
| `character-of-empty-string` | 129 in 15 code bases | 26 in 10 | 15 |
| `unsigned-loop-wraps-at-zero` | 23 in 8 code bases | 22 in 7 | 9 |

A rule is on by default from 80 % right findings. Two of the three have fewer than 20 places in all this code; every one of them was read.

## Looked for and not built

An overflow check on a stored sum or product (`C := A + B; if C < A then ..`) did not occur once in the 13 code bases searched for it. The direct form,
`if A + B < A`, is reported by `overflow-test-after-arithmetic`. Casts that cut a
number are frequent, but nearly all are meant.
