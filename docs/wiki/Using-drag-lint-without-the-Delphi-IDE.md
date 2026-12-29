# Using drag-lint without the Delphi IDE

The IDE plugin needs a recent RAD Studio. Everything drag-lint knows is also in the **DL Console** (`dl-console.exe`), a stand-alone
window that is in the setup and in the Win64 zip: [[dl-console]] describes it. This page shows how to reach it from three places: an old
Delphi, VS Code, and an AI assistant that runs commands. You need Windows x64 and one index per project, made once:

```
drag-lint index --project C:\Work\Shop.dproj --db C:\Work\_D-RAG\Shop.sqlite
```

An old project without a `.dproj` works as well: name its `.dpr`. After you have changed sources, run the same line again; only the changed
files are read. The console sees that the index has changed and offers **Refresh**; it never changes what you are reading by itself.
To see first what such a program consists of, read [[Which-components-does-my-old-program-use]].

## From an old Delphi, at the cursor

1. In Delphi choose **Tools > Configure Tools > Add**.
2. **Title**: `drag-lint: show this place`.
3. **Program**: the full path of `dl-console.exe`.
4. **Parameters**: `--file $EDNAME --line $ROW --column $COL`, without any quotes. Delphi 5 does not replace a macro that stands in quotes.
5. Put the cursor on a name in the editor and choose the new entry in the **Tools** menu.

The console finds the project of the file, opens the **Current file** tab and shows the structure of the unit, and for the name at the
cursor its usages, callers and callees, the units the file uses and its lint findings. Choose the entry again on another name: the open
window shows it, no second one starts.

For a second entry that formats the method at the cursor (2.12) use the parameters `--format-method --file $EDNAME --line $ROW --column $COL`. It shows the method before and
after and writes only when you press **Apply**; save the file first. See [format-method](format-method).

What we checked, and what we did not: the parameter line above was tried in Delphi 5 (28 December 2026): line, column and the method at the
cursor arrive. Earlier versions of this page used `--word "$CURTOKEN"`; that does not hand over the word. The macros of the old Tools menu are
described [here](https://marcocantu.com/ddh/ddh15/ddh15a.htm). A folder with blanks in its path works when the console is started by hand; from
the Delphi 5 menu it has not been tried. Save the file first: the console reads the disk, not the editor. In Delphi 6 and 7 it was
not tried: look whether `$ROW` and `$COL` are in the **Macros** list there.

If your entry still says `--word "$CURTOKEN"` (our advice up to 2.10), change it: in Delphi 5 no word arrives. Since 2.11 the bottom line of the
console says so: `The IDE sent no word (macro not replaced: remove the quotes)`. It says the same of a file, a line or a column. **Line** and
**Column** always show the place the console works with, also when it found that place by a name.

Since 2.8 the console also accepts what comes out of other quotes: a path in doubled quotes, a path with blanks and no quotes, one quote too
many, a short 8.3 name, and an empty word. If it still cannot read the file, the **Current file** tab shows the file it looked for, the command
line exactly as it arrived, and the parameter line above.

**The way back.** We found no documented way to make Delphi 5 open a file at a line from outside, so there is no ready choice for it. A
double click on a row opens the file with the program Windows has for it, or with the editor you choose in the **Settings** tab under **Double
click on a row opens**; the row shows the line number for Ctrl+O, L or your own way to go to a line.

## From VS Code

1. In the DL Console open the **Settings** tab and choose **Visual Studio Code** under **Double click on a row opens**. From now on a double click
   on a row, and a click on a line in a chart, opens VS Code at that line. The choice is remembered.
2. For the other direction add a task to `.vscode\tasks.json`:

```
{
  "label": "drag-lint: show this place",
  "type": "process",
  "command": "C:\\drag-lint\\dl-console.exe",
  "args": ["--file", "${file}", "--line", "${lineNumber}"]
}
```

3. Run it with **Terminal > Run Task**, or bind a key to it.

For completion, hover and findings while you type, VS Code can also use the language server of drag-lint: [[lsp]].

## From Claude Code, or any program that runs commands

An assistant works best with the text and JSON answers of `drag-lint.exe` itself, or with the MCP server: [[Register-MCP-Server]]. When it should show
**you** something, it starts the console with the same command:

```
dl-console --project C:\Work\Shop.dproj --show "ask butterfly --target Orders.TOrder.Post"
dl-console --project C:\Work\Shop.dproj --show "usages --name Post"
dl-console --file C:\Work\Orders.pas --line 120
```

The chart, the list or the unit appears in the window that is already open. One line in the instructions of the assistant is enough, for
example: *To show me code structure, run `dl-console --project <file> --show "<drag-lint command>"`.*

Only commands that read are run this way, and the line that ran is always on the screen. A command that writes is put into the command box
and waits for you. The DL Console calls no AI and sends nothing anywhere.

## Switches

| switch | meaning |
|---|---|
| `--file <file>` | show this unit in the Current file tab; its project is found from the index |
| `--line <n>`, `--column <n>` | the place in it, counted from 1 |
| `--word <name>` | the name at the cursor, used when the column names no symbol |
| `--show "<command>"` | run a drag-lint command that only reads and show the answer |
| `--project <file>` | open this project first |
| `--new-window` | do not use the window that is already open |