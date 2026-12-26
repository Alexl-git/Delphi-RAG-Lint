# case-else-assumed-exhaustive

Rule parameter of `used-before-assignment` and `maybe-used-before-assignment` (default 0 = unchanged). By default a `case` without an `else` arm leaves a path that assigns nothing, so a read of a variable assigned only inside the arms is reported. With the parameter set to 1 the `case` is assumed to match one of its arms, and that read is silent.

```
{ "thresholds": { "case-else-assumed-exhaustive": 1 } }
```

A read of a variable that no path assigns still fires; a `case` with an `else` is unaffected. The flow graph is shared, so `function-result-not-set` also treats such a `case` as exhaustive when the parameter is on.