# Engine isolation from user defaults (`--no-user-defaults`)

Since 1.69 (lane EXT169-CFG).

Every verb looks for a `.drag-lint.json` by walking up from the working directory and
applies its `"db"`, `"project"`, `"path"`, `"docs"`, `"watch"` and `"outputEncoding"` keys as
defaults; it says so on stderr as `(loaded defaults from <file>)`. A `"db"` key there counts as
an explicit `--db`. That is right for a person working in a project folder and wrong for an
engine COPY (a test lane, an A/B measurement, a pinned converter engine): a copy run under
a shared projects folder picked up that folder's `.drag-lint.json` and could be steered to a real database.

Any one of these makes an engine read no such file:

| How | Scope |
|---|---|
| `--no-user-defaults` on the command line | this run, and the `index --all` workers it spawns (the switch sets the environment variable below) |
| environment variable `DRAGLINT_NO_USER_DEFAULTS=1` (any value except empty or `0`) | every engine process that inherits it |
| an empty file `drag-lint.no-user-defaults` beside `drag-lint.exe` | that engine copy, whatever the caller does |
| `"settings": {"ignoreLocalConfig": true}` in the engine's own `drag-lint.json` | that engine copy (since 1.52) |

The engine's own manifest (`drag-lint.json` beside the exe, or `--config`) is still read; only
the user-level file above the working directory is skipped, and no `(loaded defaults ...)` note
is printed.

Examples:

```
drag-lint rules --no-user-defaults
set DRAGLINT_NO_USER_DEFAULTS=1
type nul > C:\TEMP\lane\engine\drag-lint.no-user-defaults
```
