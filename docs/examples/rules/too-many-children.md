---
rule: too-many-children
scope: project
---

# too-many-children

A base class with very many direct subclasses is hard to change: every change has to be checked against all of them. Often an intermediate class or an interface is missing.

## Wrong

```pascal
type
  TCommand = class end;
  TOpen = class(TCommand) end;
  TSave = class(TCommand) end;
  TClose = class(TCommand) end;
  TPrint = class(TCommand) end;
  TCopy = class(TCommand) end;
  TPaste = class(TCommand) end;
  TCut = class(TCommand) end;
  TUndo = class(TCommand) end;
  TRedo = class(TCommand) end;
  TFind = class(TCommand) end;
  TReplace = class(TCommand) end;
```

## Right

```pascal
type
  TCommand = class end;
  TFileCommand = class(TCommand) end;
  TEditCommand = class(TCommand) end;
  TOpen = class(TFileCommand) end;
  TSave = class(TFileCommand) end;
  TClose = class(TFileCommand) end;
  TPrint = class(TFileCommand) end;
  TCopy = class(TEditCommand) end;
  TPaste = class(TEditCommand) end;
  TCut = class(TEditCommand) end;
  TUndo = class(TEditCommand) end;
  TRedo = class(TEditCommand) end;
  TFind = class(TEditCommand) end;
  TReplace = class(TEditCommand) end;
```
