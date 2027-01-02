# check-texts

*Which translations are out of date?*

`check-texts` compares the kept translations of one language with the texts of the program of today. It reads only. A build server can use
the exit code.

```text
drag-lint check-texts --project <x.dproj|x.dpr|x.dpk> --language <code> [--repo <repository>]
```

| option | meaning |
|---|---|
| `--project` | the project |
| `--language` | the language, as given to [import-texts](import-texts) |
| `--repo` | the field repository. Without it its translations are counted as `not seen`, never as gone |

## Example

```text
drag-lint check-texts --project App.dproj --language de
```

```text
OUTDATED  form:uMain/btnSave/Caption
    text         "&Save all"
    was          "&Save"
    translation  "&Sichern"
check-texts: 412 valid, 1 renamed, 9 new, 1 outdated, 0 offered, 3 gone, 0 not seen
```

| word | meaning |
|---|---|
| valid | the translation was made for this text |
| renamed | the key is new, the words are the same: the next import with `--apply` writes the new key |
| new | no translation. They are only counted; `export-texts --language de --only-open` lists them |
| outdated | the text was changed after it was translated, or somebody marked the translation `fuzzy` |
| offered | no translation of its own, but one that may fit |
| gone | the text is not in the program. It stays in the file until `import-texts --remove-gone` |
| not seen | this run could not look: no `--repo`, or a file was not read to its end |

A text in a branch that this build does not compile (`{$IFDEF}`) is not gone. It needs no translation either: `export-texts` marks it `not in this build`.

## Exit codes

| code | meaning |
|---|---|
| 0 | every text for the user has a valid translation |
| 1 | some are new, outdated or only offered, or the file of the language is damaged |
| 2 | wrong arguments, or a source file was not read to its end |
| 3 | unknown option |

See also: [export-texts](export-texts), [import-texts](import-texts).
