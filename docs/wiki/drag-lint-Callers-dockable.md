# drag-lint Callers (dockable)

A window that follows the caret. For the routine or symbol under it you see at once who calls it, what it calls, where it is used, and
which form events and tests end up in it. One click on a row opens the file at the line.

## Reaching it in the IDE
drag-lint > drag-lint Callers (dockable)

Also under View > Tool Windows > drag-lint Callers. The window docks like the others, and the IDE restores it with a saved desktop.

In [DL Console](dl-console) the same view is the **Calls** page of the Current file tab. Both ask the same questions and use the same
texts, so they give the same answer.

## What it shows

| Branch | Rows |
|---|---|
| **Callers** | routines that call it, also through an interface ("through IShape.Draw") and form events. For a variable, field or property: who reads and writes it. The + opens the callers of the caller, level by level |
| **Callers in all projects of the group** | only when the manifest has a group with this project (below) |
| **Sent by**, **Handled by** | only for a command between two programs (below) |
| **Calls** | what it calls, in the order of the source. A click opens the body, not the declaration |
| **Used at** | every place that names it |
| **Form events that reach it** | events of a form that lead to it, with the number of calls between, up to 6 |
| **Tests that reach it** | DUnitX tests that lead to it, up to 6 calls. An index without tests says "this index holds no tests" |

A routine with several calls stands there once, with the number of places. "possible, one of several targets" marks a call that the
index could not tie to one routine. A list shows 200 rows; its title counts all of them.

## Callers in other projects
A shared unit is compiled into several programs, and all of them call the RTL. Name the projects that belong together in the
manifest `drag-lint.json`, with the names of its sections:

```
"indexes": { "groups": { "app": ["Client", "Server", "Tools"] } }
```

The view then has the branch **Callers in all projects of the group**. It reads every index of the group, so it asks only when you
open it. Each row names the projects that hold the caller, and the + opens its callers in the whole group. A line that starts with
"Incomplete:" names an index that is missing, old, or built without the library, so its callers can be missing. Without a group in the
manifest the view is as before.

## Commands between two programs
A client sends `cmdLoad` over a pipe, a socket or a message, and a server acts on it. No call leads from one to the other; the link is the
constant. Declare the constants in the manifest, beside the group:

```
"indexes": {
  "groups": { "app": ["Client", "Server"] },
  "protocols": [ {"name": "commands", "values": "uProto.TCommand", "transport": "named pipe"} ]
}
```

`drag-lint query border-links --candidates --group app` finds likely constants and prints the line ([query border-links](query-border-links.md)).

| Caret on | Branches |
|---|---|
| the constant | **Sent by**: each place that sends it. **Handled by**: each place that acts on it |
| the routine that sends | **Handled by**: each constant it sends, and below it who handles it |
| the handler | **Sent by**: each constant it handles, and below it who sends it |

Each row has the routine, the project and the line. A click or a double click opens the place, also in a file of another project. "no
handler in the group" and "nobody in the group sends it" are answers about the projects of the group only. Below one constant of
a routine stand 20 places at most; put the caret on the constant to see them all. While the indexes are read, the branch says "looking in
the projects of ...". A link does not prove that a message arrives.
## How it follows
* The view asks when the caret has rested for 150 ms. The editor never waits for the answer.
* On a name, it shows the symbol of that name. On a blank, a keyword, a local variable or a parameter, it shows the routine around the caret.
* Inside the same routine the tree stays as you opened it. It also stays when you click a row and the caret goes there.
* **Pin** keeps the symbol while you move about. **Unpin** goes to the place of the caret.
* **Refresh** asks again, for example after you have built the index again.
* Enter opens the selected row. The context menu has **Open**, **Show the callers of this one** and **Copy**.

## What the texts mean

| Text | Meaning |
|---|---|
| Callers: none found in this index | the symbol is known and nothing in the index calls it. Below it stands how many calls of the same name could not be tied to a routine |
| ... is not indexed | the file is in no index, or not in the one of the project. That says nothing about its callers |
| ...: 3 symbols have this name | the place does not say which one. Click the one you mean |
| This file changed after the index was built | rows and lines of this file can be old |
| An older drag-lint built this index | it lacks links that later versions find, so "none found" proves nothing there. Index the project again |
| The editor holds text that is not saved | the index does not know it yet |
| 12 files changed after the index was built | the same for the project; index it again |

## Running it from the CLI
There is no verb of its own. The same answers in a console: [find-usages](Find-Usages), `query find-callers --qname`, `find-callees`, `ask
tested-by`. An editor can ask the language server: `draglint/callView`, `draglint/callViewLevel`, `draglint/callViewUses`,
`draglint/callViewReach`, `draglint/callViewGroup` and `draglint/callViewBorder` (see AI-USAGE.md).

## What it needs
An index of the project ([index](index)). The view starts the language server of the plugin when it needs it.

## Example
Open the window and put the caret on a routine that a button calls. **Callers** shows the routine that calls it. Open that row with the +: the
form event stands below it, for example `MainForm.btnSave.OnClick`. Click it, and the form file opens at the line of the event.