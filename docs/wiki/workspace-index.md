# workspace index

Indexes every project registered in a `.drag-lint-workspace.json` workspace
config in one pass. Reach for it to (re)build all of a workspace's project
indexes together, rather than one project at a time.

## Running it from the CLI

```
drag-lint workspace index [--config <.drag-lint-workspace.json>]
```

## Where each entry is indexed

* A **project** entry (a `.dproj` / `.dpr`) goes into that project's OWN
  index: the database `drag-lint resolve-dbs --project <file>` names -- the
  manifest section that claims the project, else
  `<project folder>\_D-RAG\<project name>.sqlite`. One index per project is
  the rule everywhere else in drag-lint, so `query`, `lint-all` and the IDE
  plugin read the index this command refreshed.
* A **`scan_dir`** entry (a folder) goes into the workspace's shared folder
  index, `shared_db` in the config (default `.drag-lint-workspace.sqlite`).
  Several `scan_dir` entries share it.

Before 2.5 every entry went into the one shared database, so `index` refused
the second project ("ANOTHER project's database") and every `scan_dir` entry
("a FOLDER into a PROJECT database"), and only the first entry was indexed. A
shared database left over from that version is still stamped as the first
project's index and still refuses folders: delete that file once so the
`scan_dir` entries can rebuild it.

The run ends with `Done: N/M projects indexed ...` and exits 0 only when every
entry indexed.

## Reaching it in the IDE

CLI+internal: the plugin calls this internally from
`TDragLintProjectNotifier.SpawnIndexer (DragLint.Plugin.ProjectNotifier.pas)`. There is no menu item for it --
it is invoked in-process by the plugin, not exposed as a user-facing
command.

## What it needs

No index required to invoke the command -- `workspace index` is the command
that BUILDS the workspace's project indexes; it reads the workspace config,
not an existing index database.

## Example

Illustrative:

```
drag-lint workspace index --config .drag-lint-workspace.json
```

This would index every project registered in that workspace config.
