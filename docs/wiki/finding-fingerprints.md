# Finding fingerprints (1.72)

A fingerprint names one finding across runs. Two things use it: the baseline (`--write-baseline`, `--baseline`,
**new only** in the Structure form) and SARIF (`partialFingerprints`). Since 1.72 it is portable: the same project in
two folders, or on two machines, gives the same fingerprints, so a baseline can be committed and shared.

```
drag-lint lint-all --db <db> --write-baseline <project folder>\_D-RAG\lint-baseline.json
drag-lint lint-all --db <db> --baseline <project folder>\_D-RAG\lint-baseline.json --fail-on warning
drag-lint lint-all --db <db> --format sarif --output findings.sarif
```

## What goes into it (version 2)

SHA-256 of the rule id, the file's path relative to the root, and the trimmed text of the source line. When one run has
several findings with the same three values, the second and later ones also get a number, so two findings of a run never
share a fingerprint. Line numbers do not count: moving a line keeps its fingerprint, editing the line changes it.

The root is the first of these that exists:

1. The project's repository: the nearest folder above the project file that holds `.git` or `.hg`.
2. The project's folder, when it is under no version control.
3. Without a project: the repository of the linted path, else the folder of the index, else the folder of the path.

A file outside the root gets a path such as `../common/b.pas`, so it agrees while the folders keep their places
relative to each other. A file on another drive keeps its full path and does not agree between machines.

Both sides need the same kind of root. A repository checkout and an exported copy without `.git` differ when the project
is not in the top folder of the repository.

## The baseline file

```
{ "version": 2, "root": "../..", "fingerprints": ["..."] }
```

`root` is relative to the baseline file. A finding is old when its fingerprint is in the file, taken relative to the
root of the run or to the root the file names.

## Upgrading a version 1 baseline

A baseline written before 1.72 hashes the full path. It is still read and holds exactly what it held before: the
findings of the folder it was written for. Nothing has to be done for it to keep working there. To make it portable,
write it again in that folder:

1. `drag-lint lint-all --db <db> --baseline old.json` shows what is new. Fix or accept it: step 2 records every
   finding of the run, the new ones too.
2. `drag-lint lint-all --db <db> --write-baseline new.json` writes version 2.

An engine older than 1.72 does not match a version 2 file: it reports every finding as new. Upgrade the engine on every
machine, and the IDE plugin, before you share the new file.

## SARIF

Every result of `--format sarif` (`lint`, `lint-all`, `check-ast`) carries

```
"partialFingerprints": { "dragLintFinding/v2": "<sha-256>" }
```

It is the value the baseline file holds. With `--baseline` the remaining results keep the fingerprints they have without it.
