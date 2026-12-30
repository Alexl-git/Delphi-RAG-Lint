# OrderDesk, the demo program

`demos\OrderDesk` is a small order desk in Delphi 13 with plain VCL: customers, orders with items, a sales report
and settings. The folder holds three versions.

| Folder | What it is |
|---|---|
| `before` | the program as it looks after a few years: units in a circle, buttons that do nothing, a window nobody opens, a clipped dialog, leaks, SQL glued from text |
| `after` | the same features, repaired; `lint-all` finds nothing |
| `tiers` | the data in a Firebird database, with a server and a client; drag-lint wrote the row classes and the server units. [Its README](../../demos/OrderDesk/tiers/README.md) says what you need and how to start it |

[FAULTS.md](../../demos/OrderDesk/FAULTS.md) lists every fault with file, line and rule.
[README.md](../../demos/OrderDesk/README.md) says how to build and start the first two.

## Try it

Copy the folder first, because two of the commands change the source.

```text
drag-lint index    --project before\OrderDesk.dproj --db before.sqlite
drag-lint lint-all --db before.sqlite
drag-lint lint-all --db before.sqlite --fix --apply
drag-lint cycles   --db before.sqlite --fix --project before\OrderDesk.dproj --unit uCustomers --part all --apply
drag-lint reverse-calltree --db before.sqlite --qname uMainForm.TfrmMain.btnReportClick --direction callees --depth 5 --format dot --render calls
```

The third command repairs what is certain and checks with the compiler that the program still builds. The fourth opens
a circle of three units. The last one draws what the Report button calls; it needs Graphviz.

The index needs the platform library that drag-lint builds at setup.

## See also

- [Circular units](Circular-Uses-Report-cycles-fix-plan.md)
- [Fix all in project](Fix-all-in-project.md)
