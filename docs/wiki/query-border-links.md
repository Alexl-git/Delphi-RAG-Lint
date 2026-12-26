# query border-links

Two programs that talk over a pipe, a socket or a message have no call between them. What they share is a constant: the
client sends `cmdLoad`, the server has a `case` with `cmdLoad`. `query border-links` lists, for each constant, who sends it
and who acts on it, over all projects of a group.

## Running it from the CLI

```
drag-lint query border-links --group app --qname uProto.TCommand
```

`--group` is a group of the manifest, a `.groupproj` file, or `all`, as for
[query find-callers](query-find-callers.md). `--qname` names the constants: an enum (`Unit.TEnum`), one constant
(`Unit.CONSTANT`, or `Unit.TEnum.Value` for a value of an enum), or the constants of a
unit whose names begin alike (`Unit.PREFIX*`). `--name` keeps one constant, `--only` keeps some states.

## Declaring a protocol

The source does not say that two programs are connected. Declare it once in the manifest, and `--qname` takes the name;
without `--qname` every declared protocol is answered:

```json
"indexes": {
  "groups": {"app": ["Client", "Server"]},
  "protocols": [
    {"name": "commands", "values": "uProto.TCommand", "transport": "named pipe", "send": ["TChannel.Send"]}
  ]
}
```

| key | meaning |
|---|---|
| `values` | the constants, as for `--qname` |
| `name` | what `--qname` and the answer call it; default: `values` |
| `transport` | how the value travels, in your words; printed with each link |
| `send` | the routines that send. Without it, every call that takes the constant and every variable that keeps it counts as sending |

Use `send` when the same constants are also passed around inside one program.

## Finding the constants

When you do not know which constants two programs share, ask for likely ones:

```
drag-lint query border-links --candidates --group app
```

```text
Likely protocols in group app: 1
  uProto.TCommand  (...\shared\uProto.pas:7)
    9 of 15 constants are passed to a call in one program and tested in another
    9 of 10 calls that take one go to uProto.TChannel.Send
    for example cmdLoad
      sent by     uClient.Load  (...\client\uClient.pas:10)  [passed to uProto.TChannel.Send]  in Client
      handled by  uServer.TServer.Handle  (...\server\uServer.pas:51)  [case]  in Server
    manifest line  {"name":"TCommand","values":"uProto.TCommand"}
```

An enum counts, and so do constants of one unit whose names begin alike (`MSG_HELLO`, `MSG_BYE`, or `cdOpen`, `cdClose`). The sign is a
constant that one program passes to a call and another one tests with `case`, `if`, a dictionary, a table or an attribute, both in
files the other program does not compile. The best candidate stands first; ten are shown and the rest is counted.

Read the example before you copy the line into `"protocols"`. An enum that both programs only use for themselves can be in the list
too: a real protocol has many such constants, and most calls go to one routine. Give that routine as `send` when you want only
its calls to count. `drag-lint` never writes the line itself. Two programs that declare the same numbers in two different units, or that send text, share no
constant, and nothing is found.

## In the callers view

With a group and a protocol in the manifest, the [callers view](drag-lint-Callers-dockable.md) of RAD Studio and DL Console has the
branches **Sent by** and **Handled by**.
## What counts

| side | place | printed as |
|---|---|---|
| sends | the constant is an argument of a call, also inside `Ord(..)` or an `if` expression | `passed to <routine>` |
| sends | the constant is assigned | `stored in <variable>` |
| handles | a `case` label; a range counts for every value in it | `case`, `range` |
| handles | `=`, `<>`, or a set after `in` | `compared` |
| handles | a call, table or dictionary entry with a routine or an anonymous method beside the constant | `registered: <routine>` |
| handles | an attribute on a method or class | `attribute: <method>` |

A function that returns a string and calls nothing only gives the constant a name. It is no handler.

## States

| state | meaning |
|---|---|
| `linked` | one program sends it, and another program handles it |
| `no-handler` | sent, and no program of the group handles it |
| `no-sender` | handled, and no program of the group sends it |
| `same-side` | sent and handled, but every program that sends it compiles the handling code too: which side acts is not proved |
| `unused` | neither; counted, listed only with `--only unused` |

A link does not prove that a message arrives. `no-sender` means that no project of the group sends the constant by name:
a program outside the group, or a number computed at run time, is not seen.

Each index of the group is named at the end. One that is missing, stale, built before 2.8, or never finished by an index run gets its repair command, and
the answer says `INCOMPLETE`. An index knows what a constant is used for only after 2.8 has read the files again with a
deep scan.

## JSON and MCP

`--json` prints `group`, `complete`, `protocols` (each with `counts` and `rows`; a row has `name`, `state`, `transport`,
`file`, `line`, `sent` and `handled`) and `indexes`. The MCP tool `border_links` takes `group`, `qname`, `name` and `only`
and returns the same.

With `--candidates`, `--json` prints `candidates` (each with `values`, `constants`, `crossing`, `through`, `example` and `manifest`) and `more`.

Exit codes: 0 = constants listed, 1 = none with the asked states or no candidate, 2 = the question or the group is wrong.