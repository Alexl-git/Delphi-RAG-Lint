# OrderDesk

A small order desk in Delphi 13 with plain VCL: customers, orders with items, a sales report, settings.
The folder holds three versions:

* `before` - as such a program looks after a few years: units in a circle, buttons that do nothing,
  a window nobody opens, a clipped dialog, leaks, SQL glued from text and more.
* `after` - the same features, repaired.
* `tiers` - the data in a Firebird database, with a server and a client. drag-lint writes the row classes and the
  server units; `tiers\README.md` leads through it. `before` and `after` keep their data in a text file.

`FAULTS.md` lists every fault with file, line and rule.

## Five commands to try

Run them in this folder with a copy of `before` (two of them write into the source).
The index needs the platform library that drag-lint builds at setup.

```
drag-lint index    --project before\OrderDesk.dproj --db before.sqlite
drag-lint lint-all --db before.sqlite
drag-lint lint-all --db before.sqlite --fix --apply
drag-lint cycles   --db before.sqlite --fix --project before\OrderDesk.dproj --unit uCustomers --part all --apply
drag-lint reverse-calltree --db before.sqlite --qname uMainForm.TfrmMain.btnReportClick --direction callees --depth 5 --format dot --render calls
```

1. builds the index of the program.
2. lists the findings. `after` has none.
3. repairs what is certain (unused units, field and variable, a needless `if`, a second semicolon) and
   checks with the compiler that the program still builds. Without `--apply` it only shows what it would do.
4. opens the circle of three units by moving what ties them into small new units, and builds the program
   before and after. Use `--unit uSettings` for the second circle.
5. draws what the Report button calls (needs Graphviz).

## Build and start

Open `before\OrderDesk.dproj` or `after\OrderDesk.dproj` in RAD Studio and press F9 (Win32).

`drag-lint-lint.json` in this folder changes no rule; it keeps a configuration of a folder above
from changing what the demo shows.
