---
rule: interface-name-used-only-here
scope: project
---

# interface-name-used-only-here

Everybody who uses the unit sees RoundedUp and may start to call it. As long as only this unit needs it, it belongs in the implementation section: then it can change without a look at other units.

## Wrong

```pascal
unit Pages;

interface

function PageCount(ALines, ALinesPerPage: Integer): Integer;
function RoundedUp(AValue, AStep: Integer): Integer;

implementation

function RoundedUp(AValue, AStep: Integer): Integer;
begin
  Result := (AValue + AStep - 1) div AStep;
end;

function PageCount(ALines, ALinesPerPage: Integer): Integer;
begin
  Result := RoundedUp(ALines, ALinesPerPage);
end;

end.
```

```pascal
program PageDemo;

{$APPTYPE CONSOLE}

uses
  Pages in 'Pages.pas';

begin
  Writeln(PageCount(100, 60));
end.
```

## Right

```pascal
unit Pages;

interface

function PageCount(ALines, ALinesPerPage: Integer): Integer;

implementation

function RoundedUp(AValue, AStep: Integer): Integer;
begin
  Result := (AValue + AStep - 1) div AStep;
end;

function PageCount(ALines, ALinesPerPage: Integer): Integer;
begin
  Result := RoundedUp(ALines, ALinesPerPage);
end;

end.
```

```pascal
program PageDemo;

{$APPTYPE CONSOLE}

uses
  Pages in 'Pages.pas';

begin
  Writeln(PageCount(100, 60));
end.
```
