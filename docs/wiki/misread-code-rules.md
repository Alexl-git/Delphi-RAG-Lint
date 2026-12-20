# Misread-code rules: code that does not do what it seems to do

Six lint rules for code that reads one way and works another way. Each one reads the syntax tree and reports only what it
can prove; when a type or a mode is unknown, it stays silent. An index (`--db`) proves more thread classes, none of the
rules requires it.

```
drag-lint lint <unit.pas> --rule dangling-else
drag-lint lint-all --db <project.sqlite> --rule write-to-read-only-open,thread-com-without-coinitialize
```

| Rule | Severity | Default | CWE | Fix |
|---|---|---|---|---|
| `dangling-else` | warning | ON | CWE-483 | no |
| `except-only-reraises` | hint | ON | - | no |
| `doc-deprecated-without-directive` | hint | ON | - | no |
| `repeated-word` | hint | ON | - | no |
| `write-to-read-only-open` | warning | **OFF** | - | no |
| `thread-com-without-coinitialize` | warning | **OFF** | CWE-665 | no |

The two rules that are OFF found nothing in the 18 000 source files they were measured on, so there is no measured share
of true hits yet. Turn them on for new code, or with `--rule`.

None of them has an automatic fix: the right correction depends on what the code was meant to do.

## dangling-else

```
if csDesigning in ComponentState then
  if Assigned(OnError) then
    OnError(Self)
else
  raise;                         // runs while designing and without a handler, never at run time
```

An `else` belongs to the nearest `if`. Here it is indented like the outer one. The message names both lines. Put
`begin..end` around the inner `if`, or indent the `else` with it.

The rule also looks through `for`, `while` and `with` between the two ifs. Silent when both ifs start on one line, when the
`else` lines up with neither `if`, and when a compiler directive stands inside the outer `if`.

## except-only-reraises

```
try
  Load;
except
  raise;
end;
```

The exception leaves the block unchanged, so the `try` has no effect. Remove it, or handle the exception.

Silent as soon as one handler does anything else: `on EAbort do ;` beside `else raise` swallows one class, and
`on EAbort do raise;` in front of a handler that logs lets one class pass. Also silent when a compiler directive stands
inside the `try`.

## doc-deprecated-without-directive

```
/// <summary>Deprecated: use LoadAll.</summary>
procedure Load;                  // no caller gets a warning
```

Write `procedure Load; deprecated 'use LoadAll';`, and the compiler warns every caller. The rule reads routines and types.
The comment must stand directly above the declaration and open with the word, or hold a `<deprecated>` or `@deprecated`
tag. A comment that mentions the word inside a sentence is silent.

## repeated-word

"the the", "to to", "not not" in a comment or a string literal. Only small words are read that never stand twice in correct
text, so "that that" and "had had" are silent. The repetition may run over one line break of the same comment.

## write-to-read-only-open

```
S:= TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
S.WriteBuffer(B, 4);             // raises
```

The same for `TRegistry`: a key opened with `OpenKeyReadOnly`, or any key of an object created with `KEY_READ`, followed by
`WriteString`, `DeleteValue` and the like.

Silent when the variable is not local or is assigned twice, when the mode is not written out, and when a registry object
has another open, changes `Access` or is handed to another routine.

## thread-com-without-coinitialize

COM is initialised per thread, and a VCL application does it for the main thread only. The rule reports
`CreateOleObject`, `CreateComObject`, the ADO components and `TXMLDocument` / `LoadXMLDocument` directly in
`TThread.Execute` or in the body of `TThread.CreateAnonymousThread`. Call `CoInitialize(nil)` at the start of the thread and
`CoUninitialize` at its end.

Silent when the unit mentions `CoInitialize`, `CoInitializeEx` or `OleInitialize` anywhere, when `Execute` calls `inherited`,
inside a synchronized method, and for XML documents when the unit names another DOM vendor than MSXML.
