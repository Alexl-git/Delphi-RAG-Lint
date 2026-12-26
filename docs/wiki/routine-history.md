# routine-history

Who changed a routine last, when, and how many commits and people its lines come from.

```
drag-lint routine-history --db <file.sqlite> [--in <path prefix>] [--name <part>] [--top <n>] [--max-files <n>] [--no-names] [--json]
```

```text
Orders.TOrderList.Add  2026-06-30 by Ada North; 3 changes by 2 people in its lines; 2 lines not committed
    C:\App\Orders.pas:112
```

(The names are invented.)

| flag | meaning |
|---|---|
| `--db <file.sqlite>` | the index of the project |
| `--in <path prefix>` | only routines whose file path starts with this |
| `--name <part>` | only routines whose qualified name contains this text |
| `--top <n>` | how many are listed, the newest change first; default 50, 0 = all |
| `--max-files <n>` | how many files one run reads with git or hg; default 500, 0 = all. The next run goes on |
| `--no-names` | letters (A1, A2, ...) instead of names, for an answer you pass on |
| `--json` | the same data, schema `routine-history/1` |

## What the numbers are

drag-lint asks `git blame` or `hg annotate` from which commit each line of a routine comes. That is quick and exact for the text as
it is today, and it has limits:

* **last changed** is the newest commit one of today's lines comes from. The day is the day of the commit in UTC.
* **changes** is the number of commits the lines come from. A commit whose lines were all changed again is not counted, and one
  that only removed lines leaves no trace. The number is therefore the least that can have happened.
* A reformatted routine belongs to the person who reformatted it. git passes over the commits in the file of its setting
  `blame.ignoreRevsFile`; after you change that file, delete the history beside the index once.
* Lines you have not committed are counted apart.
* A `.mailmap` in the root of the working copy joins the spellings of one person, for git and for hg.

It tells you whom to ask. It is no measure of how much somebody works.

## Kept beside the index

The history is kept in `<index>.routine-history.txt` with the hash of each file. A second run reads only files whose text changed, or
that a commit touched since the last run. What was read is said on stderr:

```text
routine-history: history: 2 file(s) read, 310 from the store, 4 start(s) of git or hg
```

git needs one start per file, hg one per 50 files. The first run over a large project is therefore the slow one: it reads
`--max-files` files, and the next run goes on where it stopped.

The file holds the names of people, no addresses. Do not pass it on; delete it whenever you like. Nothing is written in the repository.

A file that changed after it was indexed has no history until the project is indexed again: its line numbers would not fit.

## Where else it shows

* **Hover card** ([Hover at Cursor](Hover-at-Cursor)): the line `Last changed:`. It is read from the file beside the index, so the card
  never waits for git or hg. Without that file, or when the unit changed after it, the line is left out.
* **API site**: [`site --history`](site) puts it on every routine; `--no-names` prints letters.
* **[Repair order](repair-order)**: a routine is rated by the commits of its own lines, not by those of its file.

## Exit codes

| code | meaning |
|---|---|
| 0 | answered |
| 1 | no routine with a history: no repository, no tracked file, or the files are newer than the index; stderr says which |
| 2 | usage, the index cannot be read, or a git / hg call failed (stderr says why; nothing is answered) |
| 3 | unknown flag |
