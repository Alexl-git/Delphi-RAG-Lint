---
rule: finalization-after-dependency
scope: project
also: circular-uses, cycle-participant-unit
---

# finalization-after-dependency

This unit is finalized after the report unit. Its call then reads a list that has already been freed.

## Wrong

```pascal
program Demo;

uses
  Report in 'Report.pas',
  Registry in 'Registry.pas';

begin
end.
```

```pascal
unit Report;

interface

procedure Footer;

implementation

uses
  System.Classes, Registry;

var
  Lines: TStringList;

procedure Footer;
begin
  Writeln(Lines.Count);
end;

initialization
  Lines := TStringList.Create;
  Register;

finalization
  Lines.Free;

end.
```

```pascal
unit Registry;

interface

procedure Register;

implementation

uses
  Report;

procedure Register;
begin
  Writeln('registered');
end;

initialization

finalization
  Footer;

end.
```

## Right

```pascal
program Demo;

uses
  Report in 'Report.pas',
  Registry in 'Registry.pas';

begin
end.
```

```pascal
unit Report;

interface

procedure Footer;

implementation

uses
  System.Classes, Registry;

var
  Lines: TStringList;

procedure Footer;
begin
  Writeln(Lines.Count);
end;

initialization
  Lines := TStringList.Create;
  Register;

finalization
  Lines.Free;

end.
```

```pascal
unit Registry;

interface

procedure Register;

implementation

procedure Register;
begin
  Writeln('registered');
end;

initialization

finalization
  Writeln('closed');

end.
```
