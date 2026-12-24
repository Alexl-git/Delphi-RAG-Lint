# lint

`drag-lint lint` checks a file or folder against the rule catalog and reports each finding; with `--project` it checks that the project file lists its units, and with `--fix` it previews or applies automatic fixes.

```
drag-lint lint <file.pas> --db <db>
drag-lint lint --in <f.pas> --fix --apply
```

## When to use it
Use it while editing one unit; run `lint-all` as well before calling code lint-clean.

## Main options
--rule runs only the named rules; --disable switches rules off; --profile picks a rule profile; --db names the index; --json shapes the report; --fix previews the fixes and --apply writes them.

## Pitfalls
- Project-wide rules fire only in `lint-all`.
