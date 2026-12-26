---
rule: form-mark-without-form-file
scope: project
---

# form-mark-without-form-file

The project says that the unit has a form, and there is no form file. Either the form was removed and the mark stayed, or the form file is missing from the source control.

## Wrong

```pascal
program Demo;

uses
  Vcl.Forms,
  Orders in 'Orders.pas' {OrderForm};

begin
  ExitCode := OrderCount;
end.
```

```pascal
unit Orders;

interface

function OrderCount: Integer;

implementation

function OrderCount: Integer;
begin
  Result := 0;
end;

end.
```

## Right

```pascal
program Demo;

uses
  Vcl.Forms,
  Orders in 'Orders.pas';

begin
  ExitCode := OrderCount;
end.
```

```pascal
unit Orders;

interface

function OrderCount: Integer;

implementation

function OrderCount: Integer;
begin
  Result := 0;
end;

end.
```

## Delphi 5

Delphi 5 has no .dproj: only the comment in the .dpr counts. Write the units without their scope: Forms.
