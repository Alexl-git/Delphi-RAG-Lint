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

## Full isolation: `"isolated": true` (1.70)

The switches above stop only the walked-up `.drag-lint.json`. An engine copy that must read
NOTHING shared puts `"isolated": true` at the top of its own `drag-lint.json` (the file beside
`drag-lint.exe`):

```json
{
  "isolated": true,
  "settings": { "studio": "37.0", "defaultPlatform": "Win64", "maxJobs": 1 },
  "indexes": { "outDir": "C:\\TEMP\\lane\\dbs", "sections": [] }
}
```

Precedence for an isolated engine:

1. `DRAGLINT_MANIFEST` / `--manifest` (an explicit per-run choice) -- if set, that file is the manifest;
2. otherwise the `drag-lint.json` beside the exe -- even when layout v2 has `%APPDATA%\drag-lint\drag-lint.json`;
3. no `.drag-lint.json` found by walking up from the working folder is read (no `(loaded defaults from ...)`).

`drag-lint manifest where` shows it: the manifest origin is `exe-dir`, the `appdata` rung is
`active: no`, and the local line ends `(ignored (isolated))`.

## Library Studio (1.70)

Which RAD Studio's library path a project is read against:

1. `--target-compiler` on the command line;
2. `"settings": {"studio": "<BDS key>"}` in the engine's own manifest (e.g. `"37.0"` = Delphi 13) -- beats the `.dproj`;
3. the `.dproj`'s `ProjectVersion` (e.g. `20.3` = Delphi 12 = BDS 23.0);
4. BDS 37.0 when the registry knows it, else the NEWEST installed BDS.

A named key that is not installed falls back to rung 4 with a `note: library path: ...` line.
`index` prints `Library path: BDS <key> (<why>)` whenever the key is not 37.0, `<why>` being
`target Delphi 12`, `settings.studio` or `newest installed`.
