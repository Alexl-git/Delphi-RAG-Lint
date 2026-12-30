# diff

Compares two index databases and says what changed between them, for example before and after a refactoring or a merge.

```text
drag-lint diff --db <old.sqlite> --db <new.sqlite> [--meaning] [--json]
```

The first `--db` is the old state, the second one the new state. `diff` only reads.

Without `--meaning` it lists the symbols that were added, removed or got another signature.

## Calls that change their meaning (`--meaning`)

Since 2.14. A call can lead to another routine although nobody touched it. The compiler says nothing, because both ways are correct. `--meaning` finds these places:

| Heading in the answer | `cause` in the JSON | What happened |
|---|---|---|
| A new name hides an old one | `new-name` | a new routine, type or class member has the name, and it is nearer to the call than the old one |
| A new overload takes the call | `new-overload` | a new overload fits the arguments better |
| A unit added to the uses list hides an old name | `unit-added-to-uses` | the unit was added behind the old one and has the same name |
| The order of the uses list gives a name another unit | `uses-order` | both units have the name, and the last one in the list wins |

```text
A new name hides an old one:
  StyleServices
    before: Vcl.Themes.StyleServices
    now:    MyTree.TMyTree.StyleServices(AControl: TControl = nil): TCustomStyleServices  (C:\Src\MyTree.pas:2811)
    use:    C:\Src\MyTree.pas:4664:43  in MyTree.TMyTree.Paint

note: C:\Src\Export.pas: the uses list has another order; no name comes from another unit because of it.
Summary: 1 findings; 46276 uses compared, 1401 changed for a plain reason (moved, removed, another class, override), 0 not known.
```

Another order of a uses list alone is only a note.

Not reported, because it is no surprise: the old declaration is gone or was moved to another unit, a new `override` of a method that was called before, a call whose arguments were changed too, a type or a class that is only another name for the new one now.

The exit code is 0 without a finding, 1 with at least one, 2 when the two indexes could not be compared. So a build script can stop on it.

### How to make the two indexes

Index both states of the code with the same version of drag-lint and the same component libraries:

```text
copy _D-RAG\Shop.sqlite before.sqlite
git merge new-dates
drag-lint index --project Shop.dproj --db _D-RAG\Shop.sqlite
drag-lint diff --db before.sqlite --db _D-RAG\Shop.sqlite --meaning
```

The two states can also be two folders, each with its own index.

### Limits

* Units are compared by their name, routines by their full name, overloads also by their parameters. A renamed unit or routine counts as new, and its calls are not compared.
* When a routine calls the same name several times and one more call was added, the line that is named can be the added one. The routine is right.
* A name that is not certain in one of the indexes is counted as "not known" and never reported. That happens most often when an index was built without the index of the component
  libraries; the answer says so in a note.
* Index a project (`index --project`), not only its folder: without the conditional defines of the project a branch such as `{$IFDEF VCL}` counts as left out, and two versions of a file can then differ in their uses lists only because of that.
* Property values in form files are not compared.

## Measured

Nine open source code bases, an old and a new state of each, 836,512 uses: 21 findings, each read in the source. 18 are right. 1 names the right place and the right new routine, but the wrong old one. 2 stand there only because the index was built from the folder without the defines of the project.

## What it needs

Two indexes. `drag-lint resolve-dbs --project <X.dproj>` names the one of a project.

There is no menu item in RAD Studio; this is a command only.
