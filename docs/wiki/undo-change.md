# undo-change

Takes back the last change that drag-lint wrote to a file. It knows these commands: [format-method](format-method) with `--apply`, the repairs of `lint` and `lint-all` with `--fix --apply`, and since 2.16 [rename](Rename-Symbol), [document](document) with `--apply` (also `--strip`) and [font-replace](font-replace) with `--apply`. The three new ones print the command that takes them back.

```text
drag-lint undo-change --in Orders.pas
```

Every file of that change gets its old bytes, or none. Call it again and the change before that comes back.

- When one of the files was changed since, nothing is written. The message names the copy of the old text, so you can compare and take what you need.
- A copy has a name of its own and never overwrites an older one. They are in `%LOCALAPPDATA%\drag-lint\last-change`; the environment variable `DRAGLINT_LAST_CHANGE_DIR` names another folder, for example for tests. You may delete that folder; then older changes cannot be taken back.
- A change belongs to the path of the file. In a copied or moved folder there is nothing to take back: the command says so and writes nothing.
- It also works for a repair that ran with `--no-backup`. The `.bak` files that `lint --fix --apply` leaves beside the unit are not touched.
- The index is not changed by it. Update the index after you took back a rename.
- Two repairs write in another way and are not known here: `--fix-rule redundant-cast` and the repair of `with` statements. Use the copies beside the unit or your version control.
- Other commands have an undo of their own, for example `form-colours --undo`, `form-realign --undo` and `form-remove-container --undo`.

In [DL Console](dl-console) it is **Source > Undo the last change**: after a repair on the **Commands** tab for the file of that repair, otherwise for the unit of the **Current file** tab.

`--json` prints `result` (`undone` or `failed`), `message`, `files` and `backup`, schema `undo-change/1`.