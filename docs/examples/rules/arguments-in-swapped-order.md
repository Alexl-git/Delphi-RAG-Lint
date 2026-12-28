---
rule: arguments-in-swapped-order
scope: project
---

# arguments-in-swapped-order

Both parameters are strings, so the compiler is content, and the program copies the old file over the new one. Put the arguments in the order of the declaration. When two values are turned round on purpose, leave the rule off.

## Wrong

```pascal
procedure CopyData(const ASource, ATarget: string);
begin
  Writeln(ASource, ' > ', ATarget);
end;

procedure Backup(const Source, Target: string);
begin
  CopyData(Target, Source);
end;
```

## Right

```pascal
procedure CopyData(const ASource, ATarget: string);
begin
  Writeln(ASource, ' > ', ATarget);
end;

procedure Backup(const Source, Target: string);
begin
  CopyData(Source, Target);
end;
```
