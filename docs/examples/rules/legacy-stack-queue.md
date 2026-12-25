---
rule: legacy-stack-queue
units: System.Classes, System.Contnrs, System.Generics.Collections
---

# legacy-stack-queue

The list returns a plain TObject. The cast is not checked, and a wrong item shows only when it is used.

## Wrong

```pascal
procedure Handle(AStack: TObjectStack);
begin
  Writeln(TStringList(AStack.Pop).Count);
end;
```

## Right

```pascal
procedure Handle(AStack: TStack<TStringList>);
begin
  Writeln(AStack.Pop.Count);
end;
```

## Delphi 5

Generics came with Delphi 2009; in Delphi 5 cast with as, which checks the class.
