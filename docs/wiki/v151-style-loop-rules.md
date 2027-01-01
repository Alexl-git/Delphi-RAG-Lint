# Style, loop and ordering rules (STY)

Eleven lint rules read bracketing, if-chains, loop bodies and method order. They run from
`lint <unit.pas>` and `lint-all`. Five are on by default; the six that state a house style
are off and are chosen with `--rule <id>` or the `enabled` list of the lint config.

## On by default
* **setlength-in-loop** -- `SetLength(A, Length(A) + 1)` inside a for / while / repeat /
  for-in loop copies the whole array on every pass. Size the array once, or grow it in
  larger steps. Reported at the call.
* **processmessages-in-loop** -- `Application.ProcessMessages` inside a loop lets other
  handlers, including the running one, execute mid-loop.
* **missing-begin-update** -- `.Items.Add`, `.Lines.Add`, `.Nodes.Add` (and Strings, Insert,
  Append, AddObject) in a loop repaints the control per item. Skipped when the routine
  already calls `BeginUpdate` or `DisableControls` before the loop, and since 2.8 for menus and XML
  nodes, which have no `BeginUpdate`.
* **boolean-assign-if** -- `if C then V := True else V := False` (and the negated form) for a
  variable other than `Result` (that spelling is `boolean-result-returned-directly`). Autofix:
  `V := C;` or `V := not (C);`. The edit is behaviour-preserving: the condition is evaluated
  once before and after, and exactly one assignment of a Boolean value happens.
* **loop-off-by-one** -- for-loop bounds one past the valid range: `to High(X) + 1`,
  `to X.Count + 1`, `Low(X) to Length(X)`, and counting down from the count
  (`X.Count downto 0`, `Length(X) downto 0`). The companion `off-by-one-count` covers
  `0 to X.Count`. Also `I := 0; while I <= List.Count do` when the body reads `List[I]`.
  `Length(S) downto 1` over a string is correct and is not reported.

## Off by default
* **missing-begin-end** -- the body of if / else / for / while / for-in / with is a single
  statement without begin..end, and complex enough to need one (2.18). An `else if` link, and a body that is itself begin, try,
  case or asm, are accepted. A jump body on the same line as its then / else / do (if C then Exit;,
  Exit(x), Continue, Break, raise) is accepted too (2.3): a statement added below it is visibly outside the
  branch. A jump on the line after the then still fires.

  The setting `bodies` (2.18) says which bodies are reported:

  | Value | Reported |
  |---|---|
  | `complex` (default) | a body that covers 4 lines of code or more and holds two or more control words: `if`, `else`, `for`, `while`, `repeat`, `with`, `try`, `case` |
  | `all` | every single statement, a loop or a nested `if` included; a `try` or a `case` is accepted, it has its own `end` |
  | `compound` | only a body that is itself a compound statement: `if`, `for`, `while`, `repeat`, `with`, `try`, `case`. `if A then Exit;`, `if A then Inc(I);`, an assignment and a call are accepted |

  Empty lines and lines with only a comment do not count as lines of code, and an `if` expression has no control words. The limit comes from
  216,379 bodies of one statement in 25 code bases: their authors put begin..end round 9 % of the bodies of one line, round 35 to 40 % of the longer ones
  with no or one control word, and round 53 to 64 % of those with two and more. `"thresholds": { "missing-begin-end": 2 }` lets a body hold two control words.

  ```pascal
  if Ready then            // reported: 4 lines, if and else
    if Count > 1 then
      Send(Count)
    else
      Wait;
  if Ready then            // accepted: one call, however long it is
    Send(Name,
      Address,
      City,
      Country);
  ```

  ```json
  { "enabled": ["missing-begin-end"], "params": { "missing-begin-end": { "bodies": "compound" } } }
  ```

  In RAD Studio: the rule on the page of the lint rules in `Tools > Options` has the fields `bodies` and `threshold`. `drag-lint explain
  missing-begin-end` and `rules --json` (`params`) list it. `lint --fix` brackets what is reported, so it follows the setting; a compound
  body on the line of its head (`if A then while X do ...`) goes to lines of its own, an `else` behind a body to the line of its `end`, and comments stay. A body in
  which a conditional directive starts that ends outside is left to a person. With `allow-same-line: true` such a body is accepted.
* **redundant-begin-end** -- begin..end around one statement in those positions. A then-branch
  of an if..else whose lone statement is itself an if / loop is left alone (dangling else).
  Since 2.11 it is off by default and belongs to `--profile style`; it stands down while missing-begin-end is enabled (the two ask for opposite
  spellings, and switching the off rule on is the style choice); `rules --json` reports this as
  `"yields_to": "missing-begin-end"`. With every rule on, the bracketed body is clean.
* **prefer-case** -- three or more links of an if / else-if chain compare the same plain name
  with ordinal-looking constants. String literals are left to string-if-chain. Since 2.8 silent when
  the names compared with are fields of the class (tab sheets, buttons) or `TypeInfo(T)`: `case` takes neither.
* **string-if-chain** -- three or more links compare the same plain name with string literals.
* **method-order** -- method bodies of a class in the implementation section are not in the
  order of the class declaration (one finding per class, at the first body out of place).
  Overloads are paired by occurrence; nested types and a class without a body are skipped.
* **processmessages-in-handler** -- `Application.ProcessMessages` in a routine with a
  `Sender: TObject` parameter and no loop keyword before the call.

## Limits
The chain rules look at chains of at least three links (a longer chain is reported once, at
its head). `method-order` and `processmessages-in-handler` read the source text, not the
parse tree.
