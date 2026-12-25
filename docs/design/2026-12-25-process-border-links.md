# Links over a process border -- proposal

State: rule 1 is built for 2.8 as `query border-links` and the MCP tool `border_links` (way B, in a table of its own, `value_uses`; page
`docs/wiki/query-border-links.md`). The manifest key is `indexes.protocols`. The branches "Sent by"
and "Handled by" of the callers view and `--candidates` are built too. Three more groups of real programs were tried. None has a protocol of
constants: one pair writes a handshake number as a literal and raw data, one uses window messages whose number each side declares for itself, and one repeats the numbers of the server in a unit of
their own. So the proof on a second application is an example in the tests (`v280borderui28`, WM_COPYDATA numbers with `if` and a dictionary).
The text below is the proposal as it was accepted. Question: a client sends a command, another program handles it. No call leads from one to the other,
so the callers view ends there. Which of these links can be proved from the source, and what are they worth?

## What was measured

A real client / server application (one Delphi client, one Delphi service, a shared protocol unit; 5 projects, 2.2 million references).
The two programs talk over named pipes; each message starts with a value of one enum of 45 values, declared in the shared unit. The
numbers come from the two indexes as they are today, and a script that sorted each place by the text of its source line.

| | |
|---|---|
| values of the enum | 45 |
| places that name a value | 1535 in the client, 231 in the server |
| command values the client sends | 26, at 610 places |
| of these, values with a place in the server that tests them (`case`, `=`, `<>`) | 26 of 26 |
| commands the server tests and the client never sends | 8; 3 of them are sent by the test project, 5 by none of the 5 projects |
| pairs of a sending and a handling place read in the source | 10 of 10 fit |

Three things made the raw data wrong at first, and a rule must know them:

* 45 of the 76 `case` labels in the shared unit stand in one function that turns a value into its name. It handles nothing.
* One send wrapper carries nearly everything: 601 of 609 arguments go to the same method. The value is data there, the call is not.
* A command can be handled in two steps: a general dispatcher, then a second `case` for each table.

## Rule 1 (recommended): the same enum value, passed on one side and tested on the other

A place **sends** a value when the value is an argument of a call or is assigned to a field. A place **handles** it when the value is a
`case` label or is compared with `=`, `<>` or `in`. A link joins the two when

1. both name the same value of the same enum: same full name, same source file (the identity `--group` already uses);
2. the sending place and the handling place are in different programs of one group;
3. the handling routine is not a function that only returns text.

The enum must be named by the user, in the manifest: `"protocols": ["Unit.TCommand"]`. Without that every enum of a shared unit that is
passed in one program and tested in another would look like a protocol. With it the statement is exact: "the client passes X here, the
server tests X there". It does **not** prove that the message arrives, and the answer must say so.

Uses:
* callers view: under the handling routine a branch "Sent by", under the sending routine "Handled by";
* a report: commands that are sent and never handled, and handled and never sent. On the measured application: 0 and 5.

Cost: the index has the places and the value they mean. It does not have the role (argument, `case` label, comparison). Two ways:

| | reads the role from | needs a re-parse | risk |
|---|---|---|---|
| A | the syntax tree of the source files that hold a place, at question time | no | must parse every file that holds a place: 188 files here |
| B | a new column of `refs`, filled when a file is parsed | yes, once, all indexes | none at question time; also useful for "where is this value handled" in one project |

Proposal: B, together with the next change that re-parses every index anyway. Until then `ask protocol-trace` answers for one project.

## Rule 2 (possible later): the same literal name on both sides

`CreateNamedPipe`, `CreateFileMapping` / `OpenFileMapping`, `CreateMutex`, `CreateEvent`, `RegisterWindowMessage`: two programs that pass
the same constant share the object. On the measured application the own source has 11 such calls. 4 of them create events without a name;
the names of pipes and sections are built at run time and passed as variables. **No link can be proved from a literal there.** Not worth
a rule until another application shows otherwise.

## Not proposed

* Window messages between programs (`SendMessage` with a number): 162 calls in the client with its libraries, the target is a window handle. The source does
  not say whose it is.
* Field names in the text of a message (`'TABLE=' + Name`): equal text is a guess, not a proof.
* Matching by the name of a constant alone: two programs can each have a constant of that name with another value.

## Work, if rule 1 is accepted

1. Role of an enum value reference in the index (extraction change, one re-parse). Tests: argument, assignment, `case` with one value,
   several values and a range, `=`, `<>`, `in [..]`, `set of` constants, `with`.
2. The manifest key and the join over a group (the reader of `--group` gives the indexes and the state of each).
3. The branch in the callers view, `query find-callers --group` (`how` = `sent`), the report of the two lists.
4. Check on two real applications: 20 pairs read in the source, and each entry of the two lists.
