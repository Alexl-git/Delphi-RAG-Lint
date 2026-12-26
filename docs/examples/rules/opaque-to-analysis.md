---
rule: opaque-to-analysis
no-proof: the rule stayed silent with the stand-in library of the test (trial with six calls on a Variant)
---

# opaque-to-analysis

When the target of most calls cannot be found, impact analysis and search for dead code are blind for this routine.

## Wrong

```text
procedure Run(const AObject: Variant);
begin
  AObject.Prepare;
  AObject.Execute;
  AObject.Finish;
end;
```

## Right

```text
procedure Run(const AJob: IJob);
begin
  AJob.Prepare;
  AJob.Execute;
  AJob.Finish;
end;
```
