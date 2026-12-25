---
rule: rtti-unavailable
units: System.Classes
scope: project
---

# rtti-unavailable

An enumeration with its own numbers that leave gaps has no type information. A published property of that type cannot be streamed or shown in the Object Inspector.

## Wrong

```pascal
type
  TPriority = (prLow = 1, prHigh = 10);

  TTask = class(TPersistent)
  private
    FPriority: TPriority;
  published
    property Priority: TPriority read FPriority write FPriority;
  end;
```

## Right

```pascal
type
  TPriority = (prLow, prHigh);

  TTask = class(TPersistent)
  private
    FPriority: TPriority;
  published
    property Priority: TPriority read FPriority write FPriority;
  end;
```
