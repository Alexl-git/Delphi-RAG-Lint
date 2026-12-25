---
rule: legacy-initialization-section
---

# legacy-initialization-section

A begin at the end of a unit looks like a main program and hides that the code runs when the program starts. The word initialization says it, and a finalization section can follow.

## Wrong

```pascal
unit StreamedClasses;

interface

implementation

uses
  System.Classes;

begin
  RegisterClass(TStringList);
end.
```

## Right

```pascal
unit StreamedClasses;

interface

implementation

uses
  System.Classes;

initialization
  RegisterClass(TStringList);
end.
```
