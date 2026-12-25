---
rule: fresh-instance-as-argument
scope: project
---

# fresh-instance-as-argument

The object is created for the call and the routine only reads it. Nobody keeps a reference, so nobody can free it.

## Wrong

```pascal
type
  TNames = class
  private
    FCount: Integer;
    FLast: string;
  public
    procedure Add(const AName: string);
    property Count: Integer read FCount;
    property Last: string read FLast;
  end;

procedure TNames.Add(const AName: string);
begin
  Inc(FCount);
  FLast := AName;
end;

procedure Print(ANames: TNames);
begin
  Writeln(ANames.Count);
end;

procedure Run;
begin
  Print(TNames.Create);
end;
```

## Right

```pascal
type
  TNames = class
  private
    FCount: Integer;
    FLast: string;
  public
    procedure Add(const AName: string);
    property Count: Integer read FCount;
    property Last: string read FLast;
  end;

procedure TNames.Add(const AName: string);
begin
  Inc(FCount);
  FLast := AName;
end;

procedure Print(ANames: TNames);
begin
  Writeln(ANames.Count);
end;

procedure Run;
var
  Names: TNames;
begin
  Names := TNames.Create;
  try
    Print(Names);
  finally
    Names.Free;
  end;
end;
```
